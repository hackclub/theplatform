class SimulationController < ApplicationController
  skip_before_action :require_authentication!
  before_action :require_simulation_mode!

  # POST /simulation/login
  # Body: { user_id: 123 }
  # Returns: { csrf_token: "..." }
  def login
    data = JSON.parse(request.body.read) rescue {}
    user = User.find_by(id: data["user_id"], simulation_user: true)

    unless user
      render json: { error: "Simulation user not found" }, status: :not_found
      return
    end

    session[:user_id] = user.id
    render json: { csrf_token: form_authenticity_token, user_id: user.id }
  end

  # DELETE /simulation/logout
  def logout
    session.delete(:user_id)
    head :no_content
  end

  # POST /simulation/location_ping
  # Params: latitude, longitude
  # Creates an airtag-method ping so team.current_zone resolves correctly.
  def location_ping
    user = current_user
    return head :unauthorized unless user&.team

    LocationPing.create!(
      latitude:  params[:latitude],
      longitude: params[:longitude],
      method:    :airtag,
      pinged_at: Time.now,
      user:,
      team:      user.team
    )
    head :ok
  rescue => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  private

  def require_simulation_mode!
    unless Rails.env.development? && ENV["SIMULATION_ENABLED"] == "1"
      head :forbidden
    end
  end
end
