class AdminController < ApplicationController
  before_action :require_admin!

  def users
    # Get all airtable users for reference
    @airtable_users = AirtableUser.all.index_by(&:email)

    # Start with all users
    @users = User.all

    # Apply search filter
    if params[:search].present?
      search_term = params[:search].downcase
      @users = @users.select do |user|
        user.name&.downcase&.include?(search_term) ||
        user.email&.downcase&.include?(search_term)
      end
    end

    # Apply team filter
    if params[:team].present?
      @users = @users.select do |user|
        airtable = @airtable_users[user.email]
        airtable&.team == params[:team]
      end
    end

    # Apply role filter
    if params[:role].present?
      @users = @users.select do |user|
        airtable = @airtable_users[user.email]
        airtable&.role == params[:role]
      end
    end

    # Apply number filter
    if params[:number].present?
      @users = @users.select do |user|
        airtable = @airtable_users[user.email]
        airtable&.number.to_s == params[:number]
      end
    end

    # Apply sorting
    sort_column = params[:sort] || "name"
    sort_direction = params[:direction] == "desc" ? :desc : :asc

    @users = @users.sort_by do |user|
      airtable = @airtable_users[user.email]
      case sort_column
      when "name"
        user.name.to_s.downcase
      when "email"
        user.email.to_s.downcase
      when "team"
        [ airtable&.team.to_s.downcase, airtable&.number.to_i ]
      when "number"
        airtable&.number.to_i || 0
      when "role"
        airtable&.role.to_s.downcase
      when "joined"
        user.created_at || Time.at(0)
      else
        user.name.to_s.downcase
      end
    end

    @users = @users.reverse if sort_direction == :desc

    # Get unique teams, roles, and numbers for filter dropdowns
    @teams = @airtable_users.values.map(&:team).uniq.compact.sort
    @roles = @airtable_users.values.map(&:role).uniq.compact.sort
    @numbers = @airtable_users.values.map(&:number).compact.uniq.sort_by(&:to_i)
  end

  private

  def require_admin!
    unless current_user&.admin?
      flash[:alert] = "You are not authorized to access this page."
      redirect_to root_path
    end
  end

  def sort_direction
    %w[asc desc].include?(params[:direction]) ? params[:direction] : "asc"
  end

  def sort_column
    %w[name email team number role joined].include?(params[:sort]) ? params[:sort] : "name"
  end
end
