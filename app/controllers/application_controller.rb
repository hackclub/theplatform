class ApplicationController < ActionController::Base
  skip_before_action :verify_authenticity_token

  before_action :require_authentication!
  before_action :refresh_slack_profile
  before_action :enforce_check_in!

  helper_method :current_user, :real_user, :impersonating?, :signed_in?, :current_team, :check_in_deadline, :check_in_minutes_remaining, :game_started?, :debug_check_in_mode?

  private

  def real_user
    @real_user ||= User.find_by(id: session[:user_id]) if session[:user_id]
  end

  def impersonating?
    session[:impersonating_user_id].present? && real_user&.admin?
  end

  def current_user
    @current_user ||= if impersonating?
      User.find_by(id: session[:impersonating_user_id]) || real_user
    else
      real_user
    end
  end

  def game_started?
    @_game_started ||= GameSetting.instance.game_started
  end

  # Lazily backfill cached Slack profile (avatar + preferred name) for users
  # who haven't logged in since these fields were added. The service skips the
  # API call when the cache is fresh, so this only hits Slack once per day.
  def refresh_slack_profile
    current_user&.sync_slack_profile!
  rescue StandardError => e
    Rails.logger.warn("refresh_slack_profile failed: #{e.class}: #{e.message}")
  end

  def signed_in? = current_user.present?

  def current_team
    @current_team ||= current_user&.team
  end

  def require_authentication!
    return if real_user.present?
    alert = request.path == root_path ? nil : "Please sign in to continue."
    redirect_to login_path, alert: alert
  end

  def debug_check_in_mode?
    session[:debug_check_in_minutes].present? && real_user&.admin?
  end

  def enforce_check_in!
    return unless signed_in?
    return if real_user&.admin? && !debug_check_in_mode?
    return if request.path.start_with?("/admin")
    return unless check_in_minutes_remaining&.<=(0) || current_team&.check_in_required?
    redirect_to new_team_check_in_path, alert: "Time for a team check-in! Submit a group photo to continue."
  end

  def check_in_deadline
    if debug_check_in_mode?
      Time.current + session[:debug_check_in_minutes].to_i.minutes
    else
      current_team&.check_in_deadline
    end
  end

  def check_in_minutes_remaining
    dl = check_in_deadline
    return nil unless dl
    ((dl - Time.current) / 60.0).ceil
  end

  include Pundit::Authorization

  rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized

  private

  def user_not_authorized
    flash[:alert] = "You are not authorized to perform this action."
    redirect_back fallback_location: root_path
  end
end
