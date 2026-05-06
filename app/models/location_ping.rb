# == Schema Information
#
# Table name: location_pings
#
#  id         :bigint           not null, primary key
#  latitude   :decimal(10, 7)   not null
#  longitude  :decimal(10, 7)   not null
#  pinged_at  :datetime         not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  team_id    :integer          not null
#
# Indexes
#
#  index_location_pings_on_team_id                (team_id)
#  index_location_pings_on_team_id_and_pinged_at  (team_id,pinged_at) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (team_id => teams.id)
#
class LocationPing < ApplicationRecord
  belongs_to :team
  validates :latitude, :longitude, :pinged_at, presence: true
end
