class Admin::CheckInsController < Admin::BaseController
  def index
    @check_ins = TeamCheckIn.includes({ team: :house }, :user, image_attachment: { blob: { variant_records: { image_attachment: :blob } } }).order(created_at: :desc)
    @check_ins = @check_ins.where(team: Team.find(params[:team_id])) if params[:team_id].present?
  end

  def show
    @check_in = TeamCheckIn.includes(:team, :user).find(params[:id])
  end
end
