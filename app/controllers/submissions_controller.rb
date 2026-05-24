class SubmissionsController < ApplicationController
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
