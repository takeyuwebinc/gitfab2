# frozen_string_literal: true

describe ProjectsController, type: :controller do
  let(:project) { FactoryBot.create(:user_project, is_private: true) }
  let(:stranger) { FactoryBot.create(:user) }

  it '非公開プロジェクトのスライドショーとカード一覧を第三者に見せない' do
    sign_in stranger
    get :slideshow, params: { owner_name: project.owner, project_id: project }
    expect(response).to have_http_status(:not_found)
    get :recipe_cards_list, params: { owner_name: project.owner, project_id: project }, xhr: true
    expect(response).to have_http_status(:not_found)
  end

  it '権限のない削除要求で共同編集者を消さない' do
    stranger.collaborate!(project)
    expect {
      delete :destroy, params: { owner_name: project.owner, id: project }
    }.not_to change(Collaboration, :count)
  end

  it '他人を所有者に指定したプロジェクトを作成させない' do
    sign_in stranger
    owner = project.owner
    expect {
      post :create, params: { project: { title: 'x', owner_id: owner.slug } }
    }.not_to change(Project, :count)
    expect(response).to have_http_status(:forbidden)
  end

  it '所属していないグループを所有者に指定したプロジェクトを作成させない' do
    sign_in stranger
    group = FactoryBot.create(:group)
    expect {
      post :create, params: { project: { title: 'x', owner_id: group.slug } }
    }.not_to change(Project, :count)
    expect(response).to have_http_status(:forbidden)
  end

  it '編集者が更新パラメータでプロジェクトを削除状態にできない' do
    group = FactoryBot.create(:group)
    group_project = FactoryBot.create(:group_project, owner: group, is_private: false)
    editor = FactoryBot.create(:user)
    FactoryBot.create(:membership, group: group, user: editor, role: 'editor')
    sign_in editor

    patch :update, params: { owner_name: group.slug, id: group_project.id, project: { is_deleted: true } }

    expect(group_project.reload.is_deleted).to be false
  end
end
