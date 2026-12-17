class ProjectsController < ApplicationController
  include SpamKeywordDetection
  include SpammerRestriction
  include ReadonlyModeRestriction
  include RecaptchaDetectionLogging

  layout 'project'

  before_action :load_owner, except: [:index, :new, :create, :fork, :change_order, :search]
  before_action :load_project, only: [:edit, :update, :destroy, :destroy_or_render_edit]
  before_action :restrict_readonly_mode, only: %i[create update destroy destroy_or_render_edit fork change_order]
  before_action :authenticate_user!, only: %i[new create]

  authorize_resource

  # データを変更するため、必ず authorize_resource より後に実行する
  before_action :delete_collaborations, only: [:destroy, :destroy_or_render_edit]

  def index
    projects = Project.published.includes(:figures, :owner)
    @popular_projects = ProjectAccessStatistic.access_ranking.merge(projects).limit(10)
    @featured_groups = Rails.cache.fetch("Group.access_ranking", expires_in: 1.hour) { Group.access_ranking }
    @recent_projects = projects.order(updated_at: :desc).limit(12)
    @announcements = Announcement.within_display_period
  end

  def show
    @project = @owner.projects.active.friendly.find(params[:id])

    unless can?(:read, @project)
      render_404
      return
    end

    ProjectAccessLog.log!(@project, current_user)
    @project_comments = @project.visible_project_comments.includes(:user).order(:id)
    @states = @project.states.includes(:attachments, :contributors, :figures, visible_comments: [:user], visible_annotations: [:attachments, :figures, :contributors, visible_comments: [:user]]).ordered_by_position
    @usages = @project.visible_usages.includes(:attachments, :figures, :contributors, contributions: [:contributor])
  end

  def new
    @project = current_user.projects.build
  end

  def create
    @owner = Owner.find_by(params[:project][:owner_id]) || User.active.find(current_user.id)
    unless can_create_project_for?(@owner)
      render_403
      return
    end

    @project = @owner.projects.build(project_params)
    slug = project_params[:title].gsub(/\W|\s/, 'x').downcase
    @project.name = slug

    if spammer_silent_reject?("project_create", content_type: "Project")
      redirect_to spammer_redirect_path
      return
    end

    recaptcha_result = RecaptchaVerificationService.new(request).verify(action: "project")
    if recaptcha_result.failure?
      record_recaptcha_detection_log("Project", recaptcha_result.detection_reason)
      flash.now[:alert] = recaptcha_result.error_message
      render :new, status: :unprocessable_entity
      return
    end

    if detect_spam_keyword(contents: [ @project.name, @project.title, @project.description ], content_type: "Project")
      flash.now[:alert] = spam_keyword_rejection_message
      render :new, status: :unprocessable_entity
      return
    end

    if @project.save
      redirect_to edit_project_path(@owner, @project)
    else
      render :new
    end
  end

  def edit
  end

  def update
    parameters = project_params
    if parameters.present? && parameters[:name].present?
      parameters[:name] = parameters[:name].downcase
    end

    @project.assign_attributes(parameters)

    contents_to_check = [
      @project.name,
      @project.title,
      @project.description
    ].compact

    if contents_to_check.present? && detect_spam_keyword(contents: contents_to_check, content_type: "Project")
      respond_to do |format|
        format.json { render json: { success: false, error: spam_keyword_rejection_message }, status: :unprocessable_entity }
        format.html do
          flash.now[:alert] = spam_keyword_rejection_message
          render :edit, status: :unprocessable_entity
        end
      end
      return
    end

    if @project.save
      notify_users_on_update(@project, @owner)
      respond_to do |format|
        format.json { render json: { success: true } }
        format.html { redirect_to project_path(@owner, @project) }
      end
    else
      respond_to do |format|
        format.json { render json: { success: false }, status: 400 }
        format.html { render :edit, status: 400 }
      end
    end
  end

  def destroy
    @project.soft_destroy!
    redirect_to owner_path(@project.owner)
  rescue ActiveRecord::RecordNotDestroyed, ActiveRecord::RecordNotSaved
    redirect_to owner_path(@project.owner), flash: { alert: 'Project could not be deleted.' }
  end

  def destroy_or_render_edit
    @project.soft_destroy!
    redirect_to owner_path(@project.owner)
  rescue ActiveRecord::RecordNotDestroyed, ActiveRecord::RecordNotSaved
    flash.now[:alert] = 'Project could not be deleted.'
    render :edit
  end

  def fork
    target_owner = Owner.find(params[:owner_id])
    unless can?(:manage, target_owner)
      render_404
      return
    end

    original_project = Project.find_with(params[:owner_name], params[:project_id])
    unless can?(:read, original_project)
      render_404
      return
    end

    forked_project = original_project.fork_for!(target_owner)
    path = project_path(target_owner, forked_project)

    notifiable_users = original_project.notifiable_users(current_user)
    if notifiable_users.present?
      forked_project.notify(
        notifiable_users,
        current_user,
        path,
        "#{original_project.title} was forked by #{current_user.name}."
      )
    end

    redirect_to path
  end

  def recipe_cards_list
    @project = @owner.projects.active.friendly.find(params[:project_id])
    return render_404 unless can?(:read, @project)

    render 'recipe_cards_list'
  end

  def relation_tree
    @project = @owner.projects.friendly.find(params[:project_id])
    return render_404 unless can?(:read, @project)

    @root = @project.root
    render 'relation_tree', format: 'json'
  end

  def change_order
    project = Project.find_with(params[:owner_name], params[:project_id])
    unless can?(:update, project)
      render json: { success: false }, status: 400
      return
    end

    # State が 0 枚のプロジェクトでは、並べ替えフォームは project キーを送らない。
    states_attributes = params.fetch(:project, {}).permit(states_attributes: [:id, :position])[:states_attributes]
    project.transaction do
      project.states.rearrange!(states_attributes) if states_attributes.present?
      # draft は保存のたびに作り直されるが、State の position に依存しないため、並べ替えだけでは
      # 内容が変わらず updated_at も更新されない。並べ替えもプロジェクトの更新として扱うため、明示して更新する。
      project.update!(updated_at: Time.current)
    end
    render json: { success: true }
  rescue Card::InvalidArrangement, ActiveRecord::RecordInvalid
    render json: { success: false }, status: 400
  end

  def search
    @projects = Project.published.includes(:figures, :owner)
    if params[:q].present?
      @query = params[:q].force_encoding('utf-8')
      @projects = @projects.search_draft(@query)
    end
    @projects = @projects.order(updated_at: :desc).page(params[:page])
  end

  def slideshow
    @project = @owner.projects.active.friendly.find(params[:project_id])
    return render_404 unless can?(:read, @project)

    @cards = @project.states.includes(:figures).ordered_by_position.map { |state|
      [state] + state.visible_annotations.includes(:figures).ordered_by_position
    }.flatten
    render layout: nil
  end

  private

    # 自分自身、または自分が所属するグループだけを所有者に指定できる
    def can_create_project_for?(owner)
      owner.is_a?(Group) ? current_user.is_member_of?(owner) : owner == current_user
    end

    def project_params
      if params[:project]
        params.require(:project).permit(Project.updatable_columns)
      end
    end

    def load_project
      @project = @owner.projects.active.friendly.find(params[:id] || params[:project_id])
    end

    def load_owner
      owner_id = params[:owner_name] || params[:user_id] || params[:group_id]
      owner_id.downcase!
      @owner = Owner.find(owner_id)
    end

    def delete_collaborations
      @project.collaborators.each do |collaborator|
        collaboration = collaborator.collaborations.where('project_id' => @project.id).first
        collaboration.destroy
      end
    end

    def notify_users_on_update(project, owner)
      users = project.notifiable_users current_user
      return if users.blank?

      url = project_path(owner, project)
      body = "#{project.title} was updated by #{current_user.name}."
      project.notify(users, current_user, url, body)
    end
end
