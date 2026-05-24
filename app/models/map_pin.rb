# == Schema Information
#
# Table name: map_pins
# Database name: primary
#
#  id                 :bigint           not null, primary key
#  color              :string           default("#ef4444"), not null
#  description        :text
#  latitude           :decimal(10, 7)   not null
#  longitude          :decimal(10, 7)   not null
#  title              :string           not null
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  created_by_user_id :bigint           not null
#
# Indexes
#
#  index_map_pins_on_created_by_user_id  (created_by_user_id)
#
# Foreign Keys
#
#  fk_rails_...  (created_by_user_id => users.id)
#
class MapPin < ApplicationRecord
  belongs_to :created_by_user, class_name: "User"
  validates :title, presence: true
  validates :latitude, :longitude, presence: true
  validates :color, presence: true, format: { with: /\A#[0-9a-fA-F]{6}\z/, message: "must be a valid hex color" }

  before_validation -> { self.color ||= "#ef4444" }
end
