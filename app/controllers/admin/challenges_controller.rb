class Admin::ChallengesController < Admin::BaseController
  before_action :set_challenge, only: [ :show, :edit, :update, :destroy ]
  before_action :load_zones, only: [ :new, :edit, :create, :update ]

  def index
    scope = Challenge.includes(:versions, :zones)

    scope = scope.where(general: true)  if params[:type] == "general"
    scope = scope.where(general: false) if params[:type] == "zone"

    @challenges = case params[:sort]
    when "created_asc"  then scope.order(created_at: :asc)
    when "created_desc" then scope.order(created_at: :desc)
    when "modified_asc" then scope.order(updated_at: :asc)
    when "modified_desc" then scope.order(updated_at: :desc)
    else scope.order(:title)
    end

    @pagy_challenge_versions, @challenge_versions = pagy(
      :offset,
      PaperTrail::Version.where(item_type: "Challenge").order(created_at: :desc)
    )
  end

  def show
    @challenge_submissions = if @challenge.general?
      Submission.where(challenge_id: @challenge.id)
                .includes(:user, :team, :reviewed_by_user)
                .order(created_at: :desc)
    else
      Submission.joins(:zone)
                .where(zones: { challenge_id: @challenge.id })
                .includes(:user, :team, :reviewed_by_user, :zone)
                .order(created_at: :desc)
    end
  end

  def new
    @challenge = Challenge.new
  end

  def create
    @challenge = Challenge.new(challenge_params)
    if @challenge.save
      redirect_to admin_challenges_path, notice: "Challenge created."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @challenge.update(challenge_params)
      redirect_to edit_admin_challenge_path(@challenge), notice: "Challenge updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @challenge.destroy
    redirect_to admin_challenges_path, notice: "Challenge deleted."
  end

  private

  def set_challenge
    @challenge = Challenge.find(params[:id])
  end

  def load_zones
    @zones = Zone.order(Arel.sql("CASE WHEN external_id ~ '^[0-9]+$' THEN external_id::integer ELSE NULL END IS NULL, CASE WHEN external_id ~ '^[0-9]+$' THEN external_id::integer ELSE NULL END, external_id, name"))
  end

  def challenge_params
    p = params.require(:challenge).permit(:title, :description, :value, :general, :must_keep_item, :individual_media, zone_ids: [])
    p[:zone_ids] = Array(p[:zone_ids]).reject(&:blank?).map(&:to_i)
    p
  end
end
