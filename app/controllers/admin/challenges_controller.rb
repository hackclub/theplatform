class Admin::ChallengesController < Admin::BaseController
  before_action :set_challenge, only: [ :edit, :update, :destroy ]
  before_action :load_zones, only: [ :new, :edit, :create, :update ]

  def index
    @challenges = Challenge.includes(:versions, :zones).order(:title)
    @challenge_versions = PaperTrail::Version.where(item_type: "Challenge").order(created_at: :desc).limit(200)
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
    @zones = Zone.order(Arel.sql("CAST(external_id AS INTEGER), external_id, name"))
  end

  def challenge_params
    p = params.require(:challenge).permit(:title, :description, :points, zone_ids: [])
    p[:zone_ids] = Array(p[:zone_ids]).reject(&:blank?).map(&:to_i)
    p
  end
end
