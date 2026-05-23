class Admin::ZonesController < Admin::BaseController
  before_action :set_zone, only: [ :show, :edit, :update, :destroy ]

  def index
    zones = Zone.includes(:challenge, :claims).order(Arel.sql("CASE WHEN external_id ~ '^[0-9]+$' THEN external_id::integer ELSE NULL END IS NULL, CASE WHEN external_id ~ '^[0-9]+$' THEN external_id::integer ELSE NULL END, external_id, name"))
    @filter_unmatched = params[:filter] == "unmatched"
    @zones = @filter_unmatched ? zones.where(challenge_id: nil) : zones
    @total_zones_count     = zones.size
    @unmatched_zones_count = zones.count { |z| z.challenge_id.nil? }
    @challenges = Challenge.order(:title)
    @users = User.order(:name)
    @pagy_zone_versions, @zone_versions = pagy(
      :offset,
      PaperTrail::Version.where(item_type: "Zone").order(created_at: :desc)
    )
  end

  def show
    @challenges = Challenge.order(:title)
    @users = User.order(:name)
    @pagy_zone_versions, @zone_versions = pagy(:offset, @zone.versions.order(created_at: :desc))
    @zone_submissions = @zone.submissions
                             .includes(:user, :team, :reviewed_by_user)
                             .order(created_at: :desc)
  end

  def edit
    @challenges = Challenge.order(:title)
    @teams = Team.includes(:house).order(:number)
  end

  def map_editor
    @zones = Zone.includes(:challenge).order(:name)
    @challenges = Challenge.order(:title)
  end

  def create
    zone = Zone.new(zone_params)
    if zone.save
      render json: { id: zone.id, external_id: zone.external_id,
                     name: zone.name, coordinates: (JSON.parse(zone.coordinates) rescue []) },
             status: :created
    else
      render json: { errors: zone.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def export
    zones = Zone.all.order(:name).map do |z|
      {
        id:          z.external_id || z.id,
        name:        z.name,
        coordinates: (JSON.parse(z.coordinates) rescue [])
      }
    end
    send_data JSON.pretty_generate(zones),
              filename: "zones-#{Date.today}.json",
              type: "application/json",
              disposition: "attachment"
  end

  def import
    json_source = if params[:file].present?
      params[:file].read
    elsif params[:raw_json].present?
      params[:raw_json]
    end

    return redirect_to admin_zones_path, alert: "No JSON provided." unless json_source

    result = perform_import(json_source)
    msg = "Imported #{result[:created]} new, #{result[:updated]} updated, #{result[:skipped]} skipped."
    msg += " #{result[:errors].count} error(s): #{result[:errors].first(3).join('; ')}" if result[:errors].any?
    redirect_to admin_zones_path, notice: msg
  rescue JSON::ParserError => e
    redirect_to admin_zones_path, alert: "Invalid JSON: #{e.message}"
  end

  def update
    if @zone.update(zone_params)
      respond_to do |format|
        format.html do
          destination = params[:return_to] == "edit" ? edit_admin_zone_path(@zone) : admin_zones_path(anchor: "zone-#{@zone.id}")
          redirect_to destination, notice: "Zone saved."
        end
        format.json { render json: { id: @zone.id, name: @zone.name }, status: :ok }
      end
    else
      respond_to do |format|
        format.html do
          @challenges = Challenge.order(:title)
          @users = User.includes(team: :house).order(:name)
          render :edit, status: :unprocessable_entity
        end
        format.json { render json: { errors: @zone.errors.full_messages }, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @zone.destroy
    respond_to do |format|
      format.html { redirect_to admin_zones_path, notice: "Zone deleted." }
      format.json { head :no_content }
    end
  end

  private

  def set_zone
    @zone = Zone.find(params[:id])
  end

  def zone_params
    p = params.require(:zone).permit(:challenge_id, :status, :team_id, :name, :coordinates, :external_id)
    p[:external_id] = nil if p[:external_id].blank?
    p
  end

  def perform_import(json_source)
    raw = JSON.parse(json_source)
    created = updated = skipped = 0
    errors = []

    raw.each do |data|
      external_id = data["id"].to_s
      coords      = data["coordinates"]
      name        = data["name"].to_s

      next if external_id.blank? || coords.blank?

      incoming_coords = coords.to_json
      zone = Zone.find_or_initialize_by(external_id: external_id)
      is_new = zone.new_record?

      if zone.persisted? && zone.coordinates == incoming_coords && zone.name == name
        skipped += 1
        next
      end

      zone.name        = name
      zone.coordinates = incoming_coords

      if zone.save
        is_new ? created += 1 : updated += 1
      else
        errors << "Zone #{external_id}: #{zone.errors.full_messages.join(', ')}"
      end
    rescue => e
      errors << "Zone #{data['id']}: #{e.message}"
    end

    { created: created, updated: updated, skipped: skipped, errors: errors }
  end
end
