class Admin::UsersController < Admin::BaseController
  def index
    @airtable_users = AirtableUser.all.index_by(&:email)
    @users = User.all

    if params[:search].present?
      search_term = params[:search].downcase
      @users = @users.select do |user|
        user.name&.downcase&.include?(search_term) ||
        user.email&.downcase&.include?(search_term)
      end
    end

    if params[:team].present?
      @users = @users.select do |user|
        @airtable_users[user.email]&.team == params[:team]
      end
    end

    if params[:role].present?
      @users = @users.select do |user|
        @airtable_users[user.email]&.role == params[:role]
      end
    end

    if params[:number].present?
      @users = @users.select do |user|
        @airtable_users[user.email]&.number.to_s == params[:number]
      end
    end

    sort_col = params[:sort] || "name"
    sort_dir = params[:direction] == "desc" ? :desc : :asc

    @users = @users.sort_by do |user|
      airtable = @airtable_users[user.email]
      case sort_col
      when "name"   then user.name.to_s.downcase
      when "email"  then user.email.to_s.downcase
      when "team"   then [ airtable&.team.to_s.downcase, airtable&.number.to_i ]
      when "number" then airtable&.number.to_i || 0
      when "role"   then airtable&.role.to_s.downcase
      when "joined" then user.created_at || Time.at(0)
      else user.name.to_s.downcase
      end
    end

    @users = @users.reverse if sort_dir == :desc

    @teams   = @airtable_users.values.map(&:team).uniq.compact.sort
    @roles   = @airtable_users.values.map(&:role).uniq.compact.sort
    @numbers = @airtable_users.values.map(&:number).compact.uniq.sort_by(&:to_i)
  end
end
