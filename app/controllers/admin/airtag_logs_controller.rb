class Admin::AirtagLogsController < Admin::BaseController
  def index
    @logs = AirtagApiLog.order(fetched_at: :desc).limit(500).to_a
    last_full_fetch = AirtagApiLog.where(slug: nil).order(fetched_at: :desc).first
    @next_refresh_at = last_full_fetch&.fetched_at&.+ 5.minutes
    @airtag_ping_count = LocationPing.airtag.count

    teams = Team.where.not(airtag_slug: [ nil, "" ]).includes(:house).index_by(&:id)
    last_pinged_at_by_team = LocationPing.airtag
      .where(team_id: teams.keys)
      .group(:team_id)
      .maximum(:pinged_at)

    @last_detections = teams.map do |id, team|
      { team: team, last_ping: last_pinged_at_by_team[id] }
    end.sort_by { |h| h[:last_ping] || Time.at(0) }.reverse
  end

  def refresh
    FetchAirtagLocationsJob.perform_later
    redirect_to admin_airtag_logs_path, notice: "AirTag refresh queued."
  end
end
