class Admin::ZonesController < Admin::BaseController
  before_action :set_zone, only: [ :show, :edit, :update, :destroy ]

  def index
    @zones = Zone.includes(:challenge, user: :team).order(Arel.sql("CAST(external_id AS INTEGER), external_id, name"))
    @challenges = Challenge.order(:title)
    @users = User.order(:name)
    @zone_versions = PaperTrail::Version.where(item_type: "Zone").order(created_at: :desc).limit(200)
  end

  def show
    @challenges = Challenge.order(:title)
    @users = User.order(:name)
    @zone_versions = @zone.versions.order(created_at: :desc)
  end

  def edit
    @challenges = Challenge.order(:title)
    @users = User.includes(team: :house).order(:name)
  end

  def import
    json_source = if params[:file].present?
      params[:file].read
    elsif params[:raw_json].present?
      params[:raw_json]
    end

    return redirect_to admin_zones_path, alert: "No JSON provided." unless json_source

    raw = JSON.parse(json_source)
    created = updated = 0
    errors = []

    raw.each do |data|
      external_id = data["id"].to_s
      coords      = data["coordinates"]
      name        = data["name"].to_s

      next if external_id.blank? || coords.blank?

      zone             = Zone.find_or_initialize_by(external_id: external_id)
      is_new           = zone.new_record?
      zone.name        = name
      zone.coordinates = coords.to_json

      if zone.save
        is_new ? created += 1 : updated += 1
      else
        errors << "Zone #{external_id}: #{zone.errors.full_messages.join(', ')}"
      end
    rescue => e
      errors << "Zone #{data['id']}: #{e.message}"
    end

    msg = "Imported #{created} new, #{updated} updated."
    msg += " #{errors.count} error(s): #{errors.first(3).join('; ')}" if errors.any?
    redirect_to admin_zones_path, notice: msg
  rescue JSON::ParserError => e
    redirect_to admin_zones_path, alert: "Invalid JSON: #{e.message}"
  end

  def update
    if @zone.update(zone_params)
      destination = params[:return_to] == "edit" ? edit_admin_zone_path(@zone) : admin_zones_path(anchor: "zone-#{@zone.id}")
      redirect_to destination, notice: "Zone saved."
    else
      @challenges = Challenge.order(:title)
      @users = User.includes(team: :house).order(:name)
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @zone.destroy
    redirect_to admin_zones_path, notice: "Zone deleted."
  end

  private

  def set_zone
    @zone = Zone.find(params[:id])
  end

  def zone_params
    params.require(:zone).permit(:challenge_id, :status, :user_id)
  end
end
