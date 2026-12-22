class DevelopmentController < ApplicationController
  def su
    case params[:commit]
    when 'su'
      self.current_user = User.find(params[:user_id])
    when 'reset'
      self.current_user = nil
    end
    redirect_to request.referer
  end
end
