# == Schema Information
#
# Table name: game_settings
#
#  id                  :bigint           not null, primary key
#  challenges_revealed :boolean          default(FALSE), not null
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#
class GameSetting < ApplicationRecord
  def self.instance
    first_or_create!(challenges_revealed: false)
  end
end
