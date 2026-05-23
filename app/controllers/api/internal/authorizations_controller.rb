# frozen_string_literal: true

class Api::Internal::AuthorizationsController < Api::Internal::BaseController
  def create
    hca_id = params[:hca_id]
    return render json: { error: "hca_id is required" }, status: :unprocessable_entity if hca_id.blank?

    render json: apply_profile(params), status: :ok
  end

  def batch
    users_params = Array(params[:users])
    results = users_params.filter_map do |u|
      next { hca_id: u[:hca_id], error: "missing hca_id" } if u[:hca_id].blank?
      apply_profile(u)
    end
    render json: { results: }
  end

  # Returns HCA IDs of stub users that are missing profile data.
  def stub_hca_ids
    ids = User.where.not(hca_id: nil)
              .where(name: [ nil, "" ])
              .pluck(:hca_id)
    render json: { hca_ids: ids }
  end

  private

  def apply_profile(attrs)
    user = User.find_or_initialize_by(hca_id: attrs[:hca_id])
    already_authorized = user.game_authorized_at.present?

    user.game_authorized_at ||= Time.current
    user.email          = attrs[:email]          if attrs[:email].present?          && user.email.blank?
    user.slack_id       = attrs[:slack_id]       if attrs[:slack_id].present?       && user.slack_id.blank?
    user.name           = attrs[:name]           if attrs[:name].present?           && user.name.blank?
    user.preferred_name = attrs[:preferred_name] if attrs[:preferred_name].present? && user.preferred_name.blank?
    user.avatar_url     = attrs[:avatar_url]     if attrs[:avatar_url].present?     && user.avatar_url.blank?
    user.save!

    { hca_id: attrs[:hca_id], authorized: true, already_authorized: }
  end
end
