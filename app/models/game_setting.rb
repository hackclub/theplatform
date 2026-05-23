# == Schema Information
#
# Table name: game_settings
# Database name: primary
#
#  id                      :bigint           not null, primary key
#  check_in_interval_hours :integer          default(2), not null
#  closed_score            :boolean          default(FALSE), not null
#  game_started            :boolean          default(FALSE), not null
#  game_started_at         :datetime
#  night_mode              :boolean          default(FALSE), not null
#  read_only               :boolean          default(FALSE), not null
#  tracking_start_at       :datetime
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#
class GameSetting < ApplicationRecord
  before_save :track_game_started_at

  def self.instance
    first_or_create!(game_started: false)
  end

  private

  def track_game_started_at
    return unless game_started_changed?
    self.game_started_at = game_started? ? Time.current : nil
  end
end
