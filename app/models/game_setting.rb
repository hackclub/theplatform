# == Schema Information
#
# Table name: game_settings
# Database name: primary
#
#  id                      :bigint           not null, primary key
#  check_in_interval_hours :integer          default(2), not null
#  closed_score            :boolean          default(FALSE), not null
#  default_map_lat         :decimal(10, 7)
#  default_map_lng         :decimal(10, 7)
#  default_map_zoom        :integer          default(13), not null
#  event_end_date          :date
#  event_start_date        :date
#  game_started            :boolean          default(FALSE), not null
#  game_started_at         :datetime
#  night_mode              :boolean          default(FALSE), not null
#  night_mode_started_at   :datetime
#  points_frozen           :boolean          default(FALSE), not null
#  points_frozen_at        :datetime
#  read_only               :boolean          default(FALSE), not null
#  tracking_end_at         :datetime
#  tracking_start_at       :datetime
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  slack_alerts_channel_id :string
#
class GameSetting < ApplicationRecord
  validate :validate_event_dates

  before_save :track_game_started_at
  before_save :track_points_frozen_at
  before_save :track_night_mode_started_at

  after_save :sync_freeze_pause
  after_save :sync_night_mode_pause

  # Returns the singleton GameSetting record, memoized per request/job via Current.
  # The same object is shared across all callers in the same request — do not
  # call assign_attributes without immediately saving, or you'll leak dirty state
  # into every other reader. Call GameSetting.refresh! to force a re-fetch.
  def self.instance
    Current.game_setting ||= first_or_create!(game_started: false)
  end

  def self.refresh!
    Current.game_setting = nil
  end

  private

  def validate_event_dates
    if event_start_date && event_end_date.nil?
      errors.add(:event_end_date, "is required when event start date is set")
    end
    if event_end_date && event_start_date.nil?
      errors.add(:event_start_date, "is required when event end date is set")
    end
    if event_start_date && event_end_date && event_end_date < event_start_date
      errors.add(:event_end_date, "must be on or after the event start date")
    end
  end

  def track_game_started_at
    return unless game_started_changed?
    self.game_started_at = game_started? ? Time.current : nil
  end

  def track_points_frozen_at
    return unless points_frozen_changed?
    self.points_frozen_at = points_frozen? ? Time.current : nil
  end

  def track_night_mode_started_at
    return unless night_mode_changed?
    self.night_mode_started_at = night_mode? ? Time.current : nil
  end

  def sync_freeze_pause
    return unless saved_change_to_points_frozen?
    if points_frozen?
      GamePause.create!(started_at: points_frozen_at, note: "Points frozen")
    else
      GamePause.ongoing.where(note: "Points frozen").order(:started_at).last&.update!(ended_at: Time.current)
    end
  end

  def sync_night_mode_pause
    return unless saved_change_to_night_mode?
    if night_mode?
      GamePause.create!(started_at: night_mode_started_at, note: "Night mode")
    else
      GamePause.ongoing.where(note: "Night mode").order(:started_at).last&.update!(ended_at: Time.current)
    end
  end
end
