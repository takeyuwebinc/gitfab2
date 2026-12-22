# frozen_string_literal: true

describe NotificationsController, type: :controller do
  it 'パスワードの変更前に作られたセッションを無効にする' do
    user = FactoryBot.create(:user)
    sign_in user
    expect(controller.current_user).to eq user

    User::PasswordAuth.find(user.id).update!(password: 'new-password', password_confirmation: 'new-password')
    controller.instance_variable_set(:@current_user, nil)
    expect(controller.current_user).to be_nil
  end
end
