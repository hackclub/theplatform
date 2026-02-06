class StaticPagesController < ApplicationController
  skip_before_action :require_authentication!, only: [ :login, :map ]

  def home
  end

  def login
    redirect_to home_path if signed_in?
  end

  def map
    @service = MapDataService.new
    @locations = @service.fetch_locations
    puts @locations 
    puts "all locations given"
    @markers = Gmaps4rails.build_markers(@locations) do |location, marker|
      lat = location[:latitude] || location[:lat]
      lng = location[:longitude] || location[:lng]
      label = location[:label] + location[:timestamp] || ""
      marker.lat lat
      marker.lng lng
      marker.infowindow label
    end
  end
end
