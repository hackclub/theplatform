class PointAdjustmentsController < ApplicationController
  before_action :set_team
  before_action :ensure_admin!

  def create
    @adjustment = @team.point_adjustments.new(adjustment_params)
    @adjustment.admin_user = current_user
    if @adjustment.save
      redirect_to team_path(@team), notice: "Points adjusted by #{@adjustment.amount > 0 ? '+' : ''}#{@adjustment.amount}."
    else
      redirect_to team_path(@team), alert: @adjustment.errors.full_messages.join(", ")
    end
  end

  def destroy
    @adjustment = @team.point_adjustments.find(params[:id])
    @adjustment.destroy
    redirect_to team_path(@team), notice: "Point adjustment removed."
  end

  private

  def set_team
    @team = Team.find(params[:team_id])
  end

  def adjustment_params
    params.require(:point_adjustment).permit(:amount, :reason)
  end

  def ensure_admin!
    unless current_user&.admin?
      redirect_to team_path(@team), alert: "Not authorized."
    end
  end
end
