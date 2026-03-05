class AdminController < ApplicationController
  before_action :require_admin!

  def users
    @users = User.includes(team: :house).all

    if params[:search].present?
      search_term = params[:search].downcase
      @users = @users.select do |user|
        user.name&.downcase&.include?(search_term) ||
        user.email&.downcase&.include?(search_term)
      end
    end

    if params[:team].present?
      @users = @users.select { |user| user.team&.name == params[:team] }
    end

    if params[:role].present?
      @users = @users.select { |user| user.role == params[:role] }
    end

    if params[:number].present?
      @users = @users.select { |user| user.team&.number.to_s == params[:number] }
    end

    sort_column = params[:sort] || "name"
    sort_direction = params[:direction] == "desc" ? :desc : :asc

    @users = @users.sort_by do |user|
      case sort_column
      when "name"   then user.name.to_s.downcase
      when "email"  then user.email.to_s.downcase
      when "team"   then [ user.team&.house&.name.to_s.downcase, user.team&.number.to_i ]
      when "number" then user.team&.number.to_i || 0
      when "role"   then user.role.to_s.downcase
      when "joined" then user.created_at || Time.at(0)
      else user.name.to_s.downcase
      end
    end

    @users = @users.reverse if sort_direction == :desc

    @teams   = Team.includes(:house).map(&:name).uniq.sort
    @roles   = User.pluck(:role).uniq.compact.sort
    @numbers = Team.pluck(:number).uniq.compact.sort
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
