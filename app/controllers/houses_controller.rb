class HousesController < ApplicationController
  def show
    @house = House.includes(teams: :users).find(params[:id])
    @teams = @house.teams.includes(:users).order(:number)
    @submissions = Submission.joins(team: :house)
                             .where(teams: { house_id: @house.id })
                             .includes(:challenge, :zone, :user, :team)
                             .order(created_at: :desc)
  end
end
