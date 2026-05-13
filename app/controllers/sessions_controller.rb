# frozen_string_literal: true

class SessionsController < ApplicationController
  skip_before_action :require_authentication!, only: %i[create failure]

  def create
    auth = request.env["omniauth.auth"]

    user = User.find_or_create_from_omniauth(auth)

    unless user.game_authorized?
      redirect_to login_path, alert: "Your account hasn't been authorized to access the platform yet."
      return
    end

    user.sync_slack_profile!
    session[:user_id] = user.id

    redirect_to root_path, notice: "Signed in successfully!"
  end

  def destroy
    reset_session
    redirect_to login_path, notice: "Signed out successfully!"
  end

  def failure
    redirect_to login_path, alert: "Authentication failed: #{params[:message]}"
  end
end
