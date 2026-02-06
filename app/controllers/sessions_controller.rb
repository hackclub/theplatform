# frozen_string_literal: true

class SessionsController < ApplicationController
  skip_before_action :require_authentication!, only: %i[create failure]

  def create
    auth = request.env["omniauth.auth"]
    email = auth.info.email

    unless user_exists_in_airtable?(email)
      redirect_to login_path, alert: "You are not authorized to access this application."
      return
    end

    user = User.find_or_create_from_omniauth(auth)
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

  private

  def user_exists_in_airtable?(email)
    return false if email.blank?

    begin
      airtable_user = AirtableUser.find_by(email: email)
      airtable_user.present?
    rescue StandardError => e
      Rails.logger.error "Error checking Airtable for user #{email}: #{e.message}"
      false
    end
  end
end
