class Admin::UsersController < Admin::BaseController
  def sync_profiles
    synced = 0
    User.find_each do |user|
      next if user.preferred_name.present? && user.avatar_url.present? &&
              user.slack_synced_at.present? && user.slack_synced_at > 24.hours.ago

      if user.slack_id.present?
        user.sync_slack_profile!(force: true)
        synced += 1
      elsif user.email.present?
        before = user.preferred_name
        SlackProfileService.enrich_from_email(user)
        synced += 1 if user.reload.preferred_name != before
      end
    end
    redirect_to admin_root_path, notice: "Synced #{synced} user #{"profile".pluralize(synced)}."
  end

  def import
    unless params[:csv_file].present?
      redirect_to admin_root_path, alert: "No file selected." and return
    end

    require "csv"
    created = 0
    skipped = 0
    row_errors = []

    CSV.parse(params[:csv_file].read, headers: true, header_converters: :symbol).each do |row|
      email       = row[:email]&.strip
      house_name  = row[:house]&.strip
      team_number = row[:team_number]&.strip&.to_i

      unless email.present? && house_name.present? && team_number.nonzero?
        row_errors << "Incomplete row: #{row.to_h}"
        next
      end

      if User.exists?(email: email)
        skipped += 1
        next
      end

      house = House.find_or_create_by!(name: house_name)
      team  = Team.find_or_create_by!(house: house, number: team_number)
      User.create!(email: email, team: team)
      created += 1
    end

    notice = "Imported #{created} #{"user".pluralize(created)}"
    notice += ", skipped #{skipped} existing" if skipped > 0
    notice += " (#{row_errors.count} rows had errors)" if row_errors.any?
    redirect_to admin_root_path, notice: notice
  rescue CSV::MalformedCSVError => e
    redirect_to admin_root_path, alert: "Invalid CSV: #{e.message}"
  end

  def edit
    @user = User.find(params[:id])
  end

  def update
    @user = User.find(params[:id])
    if @user.update(user_params)
      redirect_to admin_root_path, notice: "#{@user.display_name} updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    user = User.find(params[:id])
    unless user.stub?
      redirect_to admin_root_path, alert: "Only stub users can be removed." and return
    end
    user.destroy!
    redirect_to admin_root_path, notice: "Stub user removed."
  end

  def purge_stubs
    stubs = User.all.select(&:stub?)
    count = stubs.size
    stubs.each(&:destroy!)
    redirect_to admin_root_path, notice: "Removed #{count} stub #{"user".pluralize(count)}."
  end

  def create_admin
    identifier = params[:identifier]&.strip

    unless identifier.present?
      redirect_to admin_root_path, alert: "Please provide an email or Slack ID." and return
    end

    user = if identifier.include?("@")
      User.find_by(email: identifier) || User.create!(email: identifier, game_authorized_at: Time.current)
    else
      User.find_by(slack_id: identifier) || User.create!(slack_id: identifier, game_authorized_at: Time.current)
    end

    user.update!(role: "admin")
    user.update!(game_authorized_at: Time.current) if user.game_authorized_at.blank?

    if user.slack_id.present? && user.preferred_name.blank?
      user.sync_slack_profile!(force: true)
    elsif user.email.present? && user.preferred_name.blank?
      SlackProfileService.enrich_from_email(user)
    end

    redirect_to admin_root_path, notice: "#{user.reload.display_name} has been added as an admin."
  rescue => e
    redirect_to admin_root_path, alert: "Failed to add admin user: #{e.message}"
  end

  def index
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

    sort_col = params[:sort] || "name"
    sort_dir = params[:direction] == "desc" ? :desc : :asc

    @users = @users.sort_by do |user|
      case sort_col
      when "name"   then user.name.to_s.downcase
      when "email"  then user.email.to_s.downcase
      when "team"   then [ user.team&.house&.name.to_s.downcase, user.team&.number.to_i ]
      when "number" then user.team&.number.to_i || 0
      when "role"   then user.role.to_s.downcase
      when "joined" then user.created_at || Time.at(0)
      else user.name.to_s.downcase
      end
    end

    @users = @users.reverse if sort_dir == :desc

    @stub_users = User.includes(team: :house).all.select(&:stub?)
    @teams   = Team.includes(:house).map(&:name).uniq.sort
    @roles   = User.pluck(:role).uniq.compact.sort
    @numbers = Team.pluck(:number).uniq.compact.sort
  end

  private

  def user_params
    params.require(:user).permit(:phone_number, :bypass_location_modal)
  end
end
