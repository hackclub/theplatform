class LocationPingsController < ApplicationController
  def create
    if current_user.team.present?
      LocationPing.create!(
        latitude: params[:latitude],
        longitude: params[:longitude],
        method: :browser,
        pinged_at: Time.now,
        user: current_user,
        team: current_user.team
      )
    end
  end
end
