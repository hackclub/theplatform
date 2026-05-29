# == Schema Information
#
# Table name: location_pings
# Database name: primary
#
#  id         :bigint           not null, primary key
#  latitude   :decimal(10, 7)   not null
#  longitude  :decimal(10, 7)   not null
#  method     :string           default("airtag"), not null
#  pinged_at  :datetime         not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  team_id    :integer          not null
#  user_id    :bigint
#
# Indexes
#
#  index_location_pings_on_team_id                (team_id)
#  index_location_pings_on_team_id_and_pinged_at  (team_id,pinged_at) UNIQUE
#  index_location_pings_on_user_id                (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (team_id => teams.id)
#
class LocationPing < ApplicationRecord
  WARNING_BROWSER_AIRTAG_DISTANCE = 0.01
  # Max degrees a browser ping may differ from the last AirTag ping before
  # it's considered a bad fix and discarded (~2.8 km — max public transit travel in 5 min).
  MAX_BROWSER_SUPPLEMENT_DISTANCE = 0.025

  belongs_to :team
  belongs_to :user, optional: true
  validates :latitude, :longitude, :pinged_at, presence: true
  validate :within_tracking_window, on: :create

  enum :method, { airtag: "airtag", browser: "browser" }

  after_create_commit do
    if airtag?
      last_ping = team.location_pings.airtag.order(:pinged_at).last(2).first
      tracking_start = GameSetting.instance.tracking_start_at
      stale_previous = last_ping.nil? || (tracking_start && last_ping.pinged_at < tracking_start)
      last_zone = stale_previous ? nil : Zone.from_location_ping(last_ping)
      current_zone = Zone.from_location_ping(self)

      if current_zone.present? && !stale_previous && current_zone != last_zone && !GameSetting.instance.read_only?
        team.users.each do |user|
          Notification.create!(user:, notifiable: self, message: "You've entered a new zone: #{current_zone.name}! This zone is *#{current_zone.status}*.", link: Rails.application.routes.url_helpers.map_url)
        end
      end
    elsif browser?
      last_ping = user.location_pings.order(:pinged_at).last(2).first
      if far_from_team? && !last_ping&.far_from_team?
        channel = Notification.alerts_channel_id
        if channel
          message = ":siren-real: <#{Rails.application.routes.url_helpers.user_url(user)}|#{user.name}> (#{team.name}) is far from the team AirTag"
          Notification.send_slack_message(channel, message)
        end
      end
    end
  end

  def within_tracking_window
    return unless pinged_at
    settings = GameSetting.instance
    if settings.tracking_start_at && pinged_at < settings.tracking_start_at
      errors.add(:pinged_at, "is before tracking start time")
    end
    if settings.tracking_end_at && pinged_at > settings.tracking_end_at
      errors.add(:pinged_at, "is after tracking end time")
    end
  end

  def far_from_team?
    return false if airtag?

    last_airtag_ping = team.location_pings.airtag.where("pinged_at <= '#{created_at.iso8601}'").order(:pinged_at).last
    return false if last_airtag_ping.nil?

    distance_from_airtag = Math.sqrt(((latitude - last_airtag_ping.latitude) ** 2) + ((longitude - last_airtag_ping.longitude) ** 2))

    distance_from_airtag >= WARNING_BROWSER_AIRTAG_DISTANCE
  end
end
