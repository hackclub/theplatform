class LocationPing < ApplicationRecord
  belongs_to :team
  validates :latitude, :longitude, :pinged_at, presence: true
end
