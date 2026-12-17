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
end
