module AuthHelper
  def sign_in(user)
    session[:su] = user.id
    session[:su_fingerprint] = ApplicationController.session_fingerprint(user)
  end

  def sign_out
    session.delete(:su)
    session.delete(:su_fingerprint)
  end
end
