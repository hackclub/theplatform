class Admin::SubmissionsController < Admin::BaseController
  before_action :set_submission, only: [ :update ]

  def index
    @review_all = params[:review_all] == "true"

    @submissions = Submission.pending
                             .includes(:zone, :challenge, :team, :user, zone: :challenge)
                             .order(created_at: :asc)

    if !@review_all && current_user.head_house.present?
      @submissions = @submissions.where(team: current_user.head_house.teams)
    end

    scope = Submission.includes(:zone, :challenge, :team, :user, :reviewed_by_user, zone: :challenge)

    if params[:zone_q].present?
      scope = scope.joins(:zone).where(
        "zones.name LIKE :q OR zones.external_id LIKE :q", q: "%#{params[:zone_q]}%"
      )
    end

    scope = scope.where(status: params[:status]) if params[:status].present?

    sort = params[:sort] == "oldest" ? :asc : :desc
    @all_submissions = scope.order(created_at: sort)
  end

  def update
    case params[:submission_action]
    when "approve" then approve_submission
    when "reject"  then reject_submission
    else redirect_to admin_submissions_path, alert: "Unknown action."
    end
  end

  private

  def set_submission
    @submission = Submission.find(params[:id])
  end

  def approve_submission
    return redirect_back_or_to admin_submissions_path, alert: "Submission is not pending." unless @submission.pending?

    @submission.zone_id? ? approve_zone_submission : approve_general_submission
  end

  def approve_zone_submission
    zone = @submission.zone

    ActiveRecord::Base.transaction do
      @submission.update!(status: :approved, reviewed_at: Time.current, reviewed_by_user: current_user)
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
    @submission.update!(status: :approved, reviewed_at: Time.current, reviewed_by_user: current_user)
    redirect_to admin_submissions_path,
      notice: "Approved. #{@submission.team.name} completed \"#{@submission.effective_challenge.title}\"."
  rescue ActiveRecord::RecordInvalid => e
    redirect_to admin_submissions_path, alert: "Failed to approve: #{e.message}"
  end

  def reject_submission
    return redirect_back_or_to admin_submissions_path, alert: "Submission is not pending." unless @submission.pending?

    reason = params[:rejection_reason].presence || "Submission rejected."

    ActiveRecord::Base.transaction do
      @submission.update!(status: :rejected, rejection_reason: reason,
                          reviewed_at: Time.current, reviewed_by_user: current_user)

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
