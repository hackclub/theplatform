class Admin::ChallengesController < Admin::BaseController
  before_action :set_challenge, only: [ :edit, :update, :destroy ]
  before_action :load_teams, only: [ :new, :edit, :create, :update ]

  def index
    @challenges = Challenge.includes(:versions).order(:zone, :title)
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
      redirect_to admin_challenges_path, notice: "Challenge updated."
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

  def load_teams
    @teams = AirtableUser.all
      .select { |u| u.team.present? && u.number.present? }
      .map { |u| [ u.team, u.number.to_s ] }
      .uniq
      .sort_by { |color, num| [ color, num.to_i ] }
  rescue => e
    Rails.logger.error "Failed to load teams from Airtable: #{e.message}"
    @teams = []
  end

  def challenge_params
    params.require(:challenge).permit(:title, :description, :zone, :status, :team, :coordinates)
  end
end
