# frozen_string_literal: true

class Api::Internal::AuthorizationsController < Api::Internal::BaseController
  def create
    hca_id = params[:hca_id]
    return render json: { error: "hca_id is required" }, status: :unprocessable_entity if hca_id.blank?

    user = User.find_or_initialize_by(hca_id:)
    already_authorized = user.game_authorized_at.present?

    user.game_authorized_at ||= Time.current
    user.email          = params[:email]          if params[:email].present?          && user.email.blank?
    user.slack_id       = params[:slack_id]       if params[:slack_id].present?       && user.slack_id.blank?
    user.name           = params[:name]           if params[:name].present?           && user.name.blank?
    user.preferred_name = params[:preferred_name] if params[:preferred_name].present? && user.preferred_name.blank?
    user.avatar_url     = params[:avatar_url]     if params[:avatar_url].present?     && user.avatar_url.blank?
    user.save!

    render json: { authorized: true, already_authorized: }
  end
end
