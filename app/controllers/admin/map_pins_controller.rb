class Admin::MapPinsController < Admin::BaseController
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
