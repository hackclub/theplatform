# frozen_string_literal: true

class SessionsController < ApplicationController
  skip_before_action :require_authentication!, only: %i[create failure]
  skip_before_action :enforce_check_in!

  def create
    auth = request.env["omniauth.auth"]
    email = auth.info.email.to_s

    existing_user = User.find_by(hca_id: auth.uid) ||
                    User.find_by(email: email) ||
                    (auth.info.slack_id.present? && User.find_by(slack_id: auth.info.slack_id))

    authorized = AllowedEmail.allows?(email) || existing_user&.game_authorized_at.present?

    unless authorized
      redirect_to login_path, flash: { pending: "You can't log in just yet — your account hasn't been authorized. Check back soon!" }
      return
    end

    user = User.find_or_create_from_omniauth(auth)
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
