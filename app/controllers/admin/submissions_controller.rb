class Admin::SubmissionsController < Admin::BaseController
  before_action :set_submission, only: [ :show, :update, :disqualify ]

  def index
    @review_all = params[:review_all] == "true"

    @submissions = Submission.pending
                             .includes(:zone, :challenge, :team, zone: :challenge,
                                       user: :last_location_ping,
                                       media_attachment: :blob)
                             .order(created_at: :asc)

    if !@review_all && current_user.head_house.present?
      @submissions = @submissions.where(team: current_user.head_house.teams)
    end

    @duplicate_groups = find_duplicate_groups(@submissions)

    scope = Submission.includes(:zone, :challenge, :team, :reviewed_by_user, zone: :challenge,
                                user: :last_location_ping,
                                media_attachment: :blob)

    if params[:zone_q].present?
      scope = scope.joins(:zone).where(
        "zones.name LIKE :q OR zones.external_id LIKE :q", q: "%#{params[:zone_q]}%"
      )
    end

    scope = scope.where(status: params[:status]) if params[:status].present?

    case params[:challenge_type]
    when "zone"    then scope = scope.where.not(zone_id: nil)
    when "general" then scope = scope.where(zone_id: nil)
    when "closing"
      closing_ids  = Challenge.where(graded_at_closing: true).pluck(:id)
      closing_zone_ids = Zone.where(challenge_id: closing_ids).pluck(:id)
      scope = scope.where(
        "submissions.challenge_id IN (:ch) OR submissions.zone_id IN (:z)",
        ch: closing_ids.presence || [ 0 ],
        z:  closing_zone_ids.presence || [ 0 ]
      )
    end

    sort = params[:sort] == "oldest" ? :asc : :desc
    @pagy_all_submissions, @all_submissions = pagy(:offset, scope.order(created_at: sort), limit: 50)

    if current_user.head_house.present?
      @house_submissions = scope.where(team: current_user.head_house.teams).order(created_at: sort)
    end
  end

  def show
    @submission = Submission
      .includes(:challenge, :user, :team, :reviewed_by_user, { zone: :challenge }, { media_attachment: :blob })
      .find(@submission.id)

    if @submission.media.attached?
      blob = @submission.media.blob
      if blob.metadata.key?("exif")
        @exif = blob.metadata["exif"].transform_keys(&:to_sym)
      else
        @exif_pending = true
        ExtractExifJob.perform_later(blob.id)
      end
    end

    team     = @submission.team
    sub_time = @submission.created_at

    airtag_ping = team.location_pings.airtag
                      .where("pinged_at <= ?", sub_time + 5.minutes)
                      .order(:pinged_at).last
    @airtag_location = airtag_ping && {
      lat: airtag_ping.latitude.to_f,
      lng: airtag_ping.longitude.to_f,
      time: airtag_ping.pinged_at.iso8601
    }

    @submission_location = if @submission.latitude.present? && @submission.longitude.present?
      { lat: @submission.latitude.to_f, lng: @submission.longitude.to_f }
    end

    @exif_location = if @exif && @exif[:gps_latitude] && @exif[:gps_longitude]
      { lat: @exif[:gps_latitude].to_f, lng: @exif[:gps_longitude].to_f }
    end

    locs = [ @airtag_location, @submission_location, @exif_location ].compact
    @average_location = if locs.any?
      { lat: locs.sum { |l| l[:lat] } / locs.size, lng: locs.sum { |l| l[:lng] } / locs.size }
    end

    scope = if @submission.zone_id.present?
      Submission.where(team: team, zone_id: @submission.zone_id)
    elsif @submission.challenge_id.present?
      Submission.where(team: team, challenge_id: @submission.challenge_id)
    else
      Submission.none
    end
    @past_submissions = scope.where.not(id: @submission.id)
                             .includes(:user, :reviewed_by_user, { media_attachment: :blob })
                             .order(created_at: :desc)
  end

  def update
    case params[:submission_action]
    when "approve" then approve_submission
    when "reject"  then reject_submission
    else redirect_to admin_submissions_path, alert: "Unknown action."
    end
  end

  def destroy_duplicates
    ids = Array(params[:submission_ids]).map(&:to_i).uniq
    deleted = Submission.pending.where(id: ids).destroy_all
    redirect_to admin_submissions_path, notice: "Deleted #{deleted.size} duplicate submission(s)."
  end

  def disqualify
    return redirect_to admin_submission_path(@submission), alert: "Only approved submissions can be disqualified." unless @submission.approved?

    reason = params[:reason].presence || "Disqualified by admin."

    ActiveRecord::Base.transaction do
      @submission.update!(
        status:           :rejected,
        rejection_reason: reason,
        reviewed_at:      Time.current,
        reviewed_by_user: current_user
      )

      if @submission.zone_id?
        claim = Zone::Claim.find_by(submission: @submission)
        if claim
          # Restore the previous claim's end so they resume earning pts/hr
          previous_claim = claim.stolen_from
          previous_claim&.update!(stealing_claim: nil)

          claim.destroy!

          zone = @submission.zone
          if zone.claims.active.any?
            zone.update!(status: :claimed)
          elsif Submission.pending.where(zone_id: zone.id).exists?
            zone.update!(status: :pending)
          else
            zone.update!(status: :unclaimed)
          end
        end
      end
    end

    redirect_to admin_submissions_path,
      notice: "Submission disqualified. #{@submission.team.name} has lost all points earned from this challenge."
  rescue ActiveRecord::RecordInvalid => e
    redirect_to admin_submissions_path, alert: "Failed to disqualify: #{e.message}"
  end

  private

  def set_submission
    @submission = Submission.find(params[:id])
  end

  def find_duplicate_groups(submissions)
    by_user = submissions.to_a.group_by(&:user_id)
    groups = []

    by_user.each_value do |subs|
      sorted = subs.sort_by(&:created_at)
      cluster = [ sorted.first ]

      sorted[1..].each do |sub|
        if sub.created_at <= cluster.last.created_at + 1.second
          cluster << sub
        else
          groups << cluster if cluster.size > 1
          cluster = [ sub ]
        end
      end
      groups << cluster if cluster.size > 1
    end

    groups
  end

  def approve_submission
    return redirect_to admin_submissions_path, alert: "Submission is not pending." unless @submission.pending?

    @submission.zone_id? ? approve_zone_submission : approve_general_submission
  end

  def approve_zone_submission
    zone = @submission.zone

    ActiveRecord::Base.transaction do
      @submission.update!(status: :approved, reviewed_at: Time.current, reviewed_by_user: current_user,
                          review_note:  params[:review_note].presence,
                          admin_notes:  params[:admin_notes].presence || @submission.admin_notes)
      zone.update!(status: :claimed)
      last_claim = zone.claims.last
      claim = zone.claims.create!(team: @submission.team, submission: @submission)

      if last_claim.present?
        last_claim.update!(stealing_claim: claim)
      end

      Submission.pending
                .where(zone_id: zone.id)
                .where.not(id: @submission.id)
                .update_all(
                  status:               Submission.statuses[:rejected],
                  rejection_reason:     "A submission from before yours was approved",
                  reviewed_at:          Time.current,
                  reviewed_by_user_id:  current_user.id
                )
    end

    redirect_to admin_submissions_path, notice: "Approved. #{zone.name} is now claimed for #{@submission.team.name}."
  rescue ActiveRecord::RecordInvalid => e
    redirect_to admin_submissions_path, alert: "Failed to approve: #{e.message}"
  end

  def approve_general_submission
    @submission.update!(status: :approved, reviewed_at: Time.current, reviewed_by_user: current_user,
                        review_note:  params[:review_note].presence,
                        admin_notes:  params[:admin_notes].presence || @submission.admin_notes)
    redirect_to admin_submissions_path,
      notice: "Approved. #{@submission.team.name} completed \"#{@submission.effective_challenge.title}\"."
  rescue ActiveRecord::RecordInvalid => e
    redirect_to admin_submissions_path, alert: "Failed to approve: #{e.message}"
  end

  def reject_submission
    return redirect_to admin_submissions_path, alert: "Submission is not pending." unless @submission.pending?

    reason = params[:review_note].presence || "Submission rejected."

    ActiveRecord::Base.transaction do
      @submission.update!(status: :rejected, rejection_reason: reason,
                          reviewed_at: Time.current, reviewed_by_user: current_user,
                          admin_notes: params[:admin_notes].presence || @submission.admin_notes)

      if @submission.zone_id?
        zone      = @submission.zone
        remaining = Submission.pending.where(zone_id: zone.id).where.not(id: @submission.id).exists?
        zone.update!(status: :unclaimed) if zone.claims.empty? && !remaining
        zone.update!(status: :claimed) if zone.claims.any? && !remaining
      end
    end

    redirect_to admin_submissions_path, notice: "Submission rejected."
  rescue ActiveRecord::RecordInvalid => e
    redirect_to admin_submissions_path, alert: "Failed to reject: #{e.message}"
  end
end
