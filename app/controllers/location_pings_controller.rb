class LocationPingsController < ApplicationController
  def create
    # if current_user.team.present?
    #   LocationPing.find_or_create_by(team: current_user.team, pinged_at: Time.current.floor) do |p|
    #     p.latitude  = params[:latitude]
    #     p.longitude = params[:longitude]
    #     p.method    = :browser
    #     p.user      = current_user
    #   end
    # end

    head :ok
  end
end
