# frozen_string_literal: true

class Api::Internal::BaseController < ActionController::API
  before_action :authenticate_internal_token!

  private

  def authenticate_internal_token!
    expected = ENV["INTERNAL_API_TOKEN"].presence
    return render json: { error: "Server misconfiguration: INTERNAL_API_TOKEN not set" }, status: :internal_server_error if expected.nil?

    token = request.headers["Authorization"]&.delete_prefix("Bearer ")&.strip
    render json: { error: "Unauthorized" }, status: :unauthorized unless token == expected
  end
end
