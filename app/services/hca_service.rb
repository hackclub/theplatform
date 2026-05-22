# frozen_string_literal: true

class HCAService
  BASE_URL = Rails.application.config.hack_club_auth.base_url

  def initialize(access_token)
    @conn = Faraday.new(url: BASE_URL) do |f|
      f.request :json
      f.response :json, parser_options: { symbolize_names: true }
      f.response :raise_error
      f.headers["Authorization"] = "Bearer #{access_token}"
    end
  end

  def self.with_program_key
    key = ENV["HCA_PROGRAM_KEY"]
    raise "HCA_PROGRAM_KEY is not configured" if key.blank?
    new(key)
  end

  def me = @conn.get("/api/v1/me").body

  # Fetch a single identity by public HCA ID (ident!xxxxx).
  # Requires a program key with appropriate scopes.
  def identity(hca_id)
    @conn.get("/api/v1/identities/#{hca_id}").body
  rescue Faraday::ResourceNotFound
    nil
  end

  def check_verification(idv_id: nil, email: nil, slack_id: nil)
    params = { idv_id:, email:, slack_id: }.compact
    raise ArgumentError, "Provide one of: idv_id, email, or slack_id" if params.empty?

    @conn.get("/api/external/check", params).body
  end
end
