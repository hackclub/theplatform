class Admin::ChallengesController < Admin::BaseController
  before_action :set_challenge, only: [ :show, :edit, :update, :destroy ]
  before_action :load_zones, only: [ :new, :edit, :create, :update ]

  def index
    scope = Challenge.includes(:versions, :zones).with_rich_text_description

    scope = scope.where(general: true)  if params[:type] == "general"
    scope = scope.where(general: false) if params[:type] == "zone"

    scope = scope.where(general: false).where.missing(:zones) if params[:zones] == "none"
    scope = scope.joins(:zones).distinct         if params[:zones] == "has"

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

  def export
    challenges = Challenge.order(:title).map do |c|
      {
        title:            c.title,
        description:      c.description.body&.to_html.to_s,
        value:            c.value,
        general:          c.general,
        must_keep_item:   c.must_keep_item,
        individual_media: c.individual_media
      }
    end

    payload = {
      exported_at: Time.current.iso8601,
      challenges:  challenges
    }

    send_data JSON.pretty_generate(payload),
              filename: "hctg-challenges-#{Date.today}.json",
              type: "application/json",
              disposition: "attachment"
  end

  def import
    json_source = if params[:file].present?
      params[:file].read
    elsif params[:raw_json].present?
      params[:raw_json]
    end

    return redirect_to admin_challenges_path, alert: "No JSON provided." unless json_source

    data       = JSON.parse(json_source)
    created    = 0
    updated    = 0
    skipped    = 0
    errors     = []

    (data["challenges"] || []).each do |c_data|
      title = c_data["title"].to_s.strip
      next if title.blank?

      challenge = Challenge.find_or_initialize_by(title: title)
      is_new    = challenge.new_record?

      unchanged = !is_new &&
        challenge.value           == (c_data["value"] || 100).to_i &&
        challenge.general         == !!c_data["general"] &&
        challenge.must_keep_item  == !!c_data["must_keep_item"] &&
        challenge.individual_media == !!c_data["individual_media"]

      if unchanged && c_data["description"].blank?
        skipped += 1
        next
      end

      challenge.value           = c_data["value"] || 100
      challenge.general         = !!c_data["general"]
      challenge.must_keep_item  = !!c_data["must_keep_item"]
      challenge.individual_media = !!c_data["individual_media"]
      challenge.description     = c_data["description"] if c_data["description"].present?

      if challenge.save
        is_new ? created += 1 : updated += 1
      else
        errors << "\"#{title}\": #{challenge.errors.full_messages.join(', ')}"
      end
    rescue => e
      errors << "\"#{c_data['title']}\": #{e.message}"
    end

    msg = "#{created} created, #{updated} updated, #{skipped} skipped."
    msg += " #{errors.count} error(s): #{errors.first(3).join('; ')}" if errors.any?
    redirect_to admin_challenges_path, notice: msg
  rescue JSON::ParserError => e
    redirect_to admin_challenges_path, alert: "Invalid JSON: #{e.message}"
  end

  private

  def set_challenge
    @challenge = Challenge.find(params[:id])
  end

  def load_zones
    @zones = Zone.order(Arel.sql("CASE WHEN external_id ~ '^[0-9]+$' THEN external_id::integer ELSE NULL END IS NULL, CASE WHEN external_id ~ '^[0-9]+$' THEN external_id::integer ELSE NULL END, external_id, name"))
  end

  def challenge_params
    p = params.require(:challenge).permit(:title, :description, :value, :general, :must_keep_item, :individual_media, :graded_at_closing, :live_event, :starts_at, :ends_at, zone_ids: [])
    p[:zone_ids] = Array(p[:zone_ids]).reject(&:blank?).map(&:to_i)
    p
  end
end
