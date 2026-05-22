# == Schema Information
#
# Table name: game_settings
# Database name: primary
#
#  id           :bigint           not null, primary key
#  game_started :boolean          default(FALSE), not null
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#
class GameSetting < ApplicationRecord
  def self.instance
    first_or_create!(game_started: false)
  end
end
