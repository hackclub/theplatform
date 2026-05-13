# frozen_string_literal: true

class Api::Internal::AuthorizationsController < Api::Internal::BaseController
  def create
    hca_id = params[:hca_id]
    return render json: { error: "hca_id is required" }, status: :unprocessable_entity if hca_id.blank?

    user = User.find_or_initialize_by(hca_id:)
    already_authorized = user.game_authorized_at.present?

    unless already_authorized
      user.game_authorized_at = Time.current
      user.save!
    end

    render json: { authorized: true, already_authorized: }
  end
end
