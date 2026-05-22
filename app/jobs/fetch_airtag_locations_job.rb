class FetchAirtagLocationsJob < ApplicationJob
  def perform
    MapDataService.new.force_fetch
  end
end
