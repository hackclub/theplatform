class SubmissionsController < ApplicationController
  before_action :require_team!, only: [ :index, :update, :export ]
  before_action :set_submission, only: [ :update ]

  def index
    @view = params[:view] == "all" ? "all" : "mine"

    if @view == "all"
      @grouped = load_public_submissions
    else
      @grouped = load_team_submissions
    end
  end

  def export
    team = current_user.team
    submissions = team.submissions
                      .includes(TEAM_INCLUDES)
                      .order(created_at: :desc)

    csv = CSV.generate(headers: true) do |csv|
      csv << [ "ID", "Challenge", "Type", "Status", "Submitted By", "Submitted At",
               "Reviewed At", "Review Note", "Rejection Reason", "Public" ]
      submissions.each do |s|
        ch = s.effective_challenge
        csv << [
          s.id,
          ch&.title,
          s.zone_id? ? "Zone (#{s.zone&.name})" : "General",
          s.status,
          s.user.display_name,
          s.created_at.strftime("%Y-%m-%d %H:%M"),
          s.reviewed_at&.strftime("%Y-%m-%d %H:%M"),
          s.review_note,
          s.rejection_reason,
          s.public ? "yes" : "no"
        ]
      end
    end

    send_data csv, filename: "submissions-team-#{team.number}.csv", type: "text/csv"
  end

  def update
    if @submission.update(public: params.dig(:submission, :public) == "1")
      redirect_to submissions_path, notice: "Submission updated."
    else
      redirect_to submissions_path, alert: @submission.errors.full_messages.to_sentence
    end
  end

  def create
    setting = GameSetting.instance
    return redirect_to root_path, alert: "Submissions are currently disabled." if setting.read_only?

    if params[:submission][:challenge_id].present?
      create_general
    else
      create_zone(setting)
    end
  end

  private

  def require_team!
    redirect_to root_path, alert: "You must be on a team." unless current_user.team
  end

  def set_submission
    @submission = current_user.team.submissions.find(params[:id])
  end

  TEAM_INCLUDES = [ :challenge, :zone, :user, { zone: :challenge, media_attachment: :blob } ].freeze

  def load_team_submissions
    submissions = current_user.team.submissions
                              .includes(TEAM_INCLUDES)
                              .order(created_at: :desc)
    group_submissions(submissions)
  end

  def load_public_submissions
    submissions = Submission.public_submissions
                            .includes([ :team ] + TEAM_INCLUDES)
                            .order(created_at: :desc)
    group_submissions(submissions)
  end

  def group_submissions(submissions)
    submissions.group_by { |s| s.effective_challenge }.sort_by { |ch, _| ch&.title.to_s }
  end

  def create_zone(setting = GameSetting.instance)
    return redirect_to root_path, alert: "Zone challenges are disabled during night mode." if setting.night_mode?

    zone = Zone.find(params[:submission][:zone_id])
    team = current_user.team

    return redirect_to root_path, alert: "You must be on a team to submit." unless team
    return redirect_to root_path, alert: "Your team is not detected inside this zone." unless team.current_zone == zone
    return redirect_to root_path, alert: "Your team already has a pending submission for this zone." if Submission.pending.where(zone_id: zone.id, team_id: team.id).exists?

    submission = Submission.new(zone: zone, user: current_user, team: team)
    submission.media.attach(params[:submission][:media])

    begin
      if submission.save
        zone.pending! if zone.unclaimed?
        zone.challenged! if zone.claimed?
        redirect_to root_path, notice: "Submission received! An admin will review it shortly."
      else
        redirect_to root_path, alert: submission.errors.full_messages.to_sentence
      end
    rescue ActiveRecord::RecordNotUnique
      redirect_to root_path, alert: "Your team already has a pending submission for this zone."
    end
  end

  def create_general
    return redirect_to root_path, alert: "Submissions are closed during night mode." if GameSetting.instance.night_mode?

    challenge = Challenge.find(params[:submission][:challenge_id])
    team      = current_user.team

    return redirect_to root_path, alert: "You must be on a team to submit." unless team
    return redirect_to root_path, alert: "Your team has already completed this challenge." if Submission.approved.where(challenge_id: challenge.id, team_id: team.id).exists?
    return redirect_to root_path, alert: "Your team already has a pending submission for this challenge." if Submission.pending.where(challenge_id: challenge.id, team_id: team.id).exists?

    ping = team.location_pings.order(:pinged_at).last
    submission = Submission.new(
      challenge:  challenge,
      user:       current_user,
      team:       team,
      latitude:   ping&.latitude,
      longitude:  ping&.longitude
    )
    submission.media.attach(params[:submission][:media])

    begin
      if submission.save
        redirect_to root_path, notice: "Submission received! An admin will review it shortly."
      else
        redirect_to root_path, alert: submission.errors.full_messages.to_sentence
      end
    rescue ActiveRecord::RecordNotUnique
      redirect_to root_path, alert: "Your team already has a pending submission for this challenge."
    end
  end
end
