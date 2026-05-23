class Admin::MapPinsController < Admin::BaseController
  def index
    @map_pins = MapPin.includes(:created_by_user).order(created_at: :desc)
    @map_pins_json = @map_pins.map do |p|
      { id: p.id, title: p.title, description: p.description, lat: p.latitude.to_f, lng: p.longitude.to_f, color: p.color || "#ef4444" }
    end
  end

  def create
    pin = MapPin.new(
      title: params[:title].to_s.strip,
      description: params[:description].to_s.strip.presence,
      latitude: params[:latitude],
      longitude: params[:longitude],
      color: params[:color].to_s.strip.presence || "#ef4444",
      created_by_user: current_user
    )
    if pin.save
      render json: {
        id: pin.id,
        title: pin.title,
        description: pin.description,
        lat: pin.latitude.to_f,
        lng: pin.longitude.to_f,
        color: pin.color
      }, status: :created
    else
      render json: { error: pin.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end
  end

  def destroy
    pin = MapPin.find(params[:id])
    pin.destroy!
    head :no_content
  end
end
