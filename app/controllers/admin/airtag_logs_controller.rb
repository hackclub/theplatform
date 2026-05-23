class Admin::AirtagLogsController < Admin::BaseController
  def index
    @logs = AirtagApiLog.order(fetched_at: :desc).limit(500).to_a
    @next_refresh_at = @logs.first&.fetched_at&.+ 5.minutes
    @airtag_ping_count = LocationPing.airtag.count

    @airtag_teams = Team.where.not(airtag_slug: nil).includes(:house).order(:number)
    if @airtag_teams.any?
      latest_ping_ids = LocationPing.airtag
        .where(team_id: @airtag_teams.map(&:id))
        .select("DISTINCT ON (team_id) id")
        .order("team_id, pinged_at DESC")
      @last_ping_by_team = LocationPing.where(id: latest_ping_ids).index_by(&:team_id)
    else
      @last_ping_by_team = {}
    end
  end

  def refresh
    FetchAirtagLocationsJob.perform_later
    redirect_to admin_airtag_logs_path, notice: "AirTag refresh queued."
  end
end
