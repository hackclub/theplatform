class Admin::ImpersonationsController < Admin::BaseController
  skip_before_action :enforce_check_in!

  def create
    user = User.find(params[:user_id])
    session[:impersonating_user_id] = user.id
    redirect_to root_path, notice: "Now impersonating #{user.display_name}."
  end

  def destroy
    session.delete(:impersonating_user_id)
    redirect_to admin_root_path, notice: "Stopped impersonating."
  end
end
