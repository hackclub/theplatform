class TeamCheckInsController < ApplicationController
  skip_before_action :enforce_check_in!

  def new
    @check_in = TeamCheckIn.new
  end

  def create
    team = current_team
    return redirect_to root_path, alert: "You are not on a team." unless team

    @check_in = TeamCheckIn.new(team: team, user: current_user)
    @check_in.image.attach(params[:team_check_in][:image])

    if @check_in.save
      session.delete(:debug_check_in_minutes)
      redirect_to root_path, notice: "Check-in submitted!"
    else
      render :new, status: :unprocessable_entity
    end
  end
end
