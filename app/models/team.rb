# == Schema Information
#
# Table name: teams
# Database name: primary
#
#  id                :bigint           not null, primary key
#  airtag_slug       :string
#  force_geolocation :boolean          default(FALSE), not null
#  last_synced_at    :datetime
#  name              :string
#  number            :integer          not null
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  captain_id        :bigint
#  house_id          :bigint           not null
#
# Indexes
#
#  index_teams_on_captain_id           (captain_id)
#  index_teams_on_house_id             (house_id)
#  index_teams_on_house_id_and_number  (house_id,number) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (house_id => houses.id)
#
class Team < ApplicationRecord
  has_paper_trail
  belongs_to :house
  belongs_to :captain, class_name: "User", optional: true
  has_many :users, dependent: :nullify
  has_many :location_pings, dependent: :destroy
  has_many :claims, class_name: "Zone::Claim"
  has_many :submissions
  has_many :point_adjustments, dependent: :destroy
  has_many :check_ins, class_name: "TeamCheckIn", dependent: :destroy

  has_one_attached :avatar

  validates :number, presence: true, uniqueness: { scope: :house_id }
  validates :airtag_slug, uniqueness: { allow_blank: true }

  def default_name
    "#{house.name} #{number}"
  end

  def name
    self[:name].presence || default_name
  end

  attr_writer :points

  def points
    @points ||= Team.points_by_id([ self ])[id]
  end

  def self.preload_points(teams)
    teams = teams.to_a
    totals = points_by_id(teams)
    teams.each { |team| team.points = totals[team.id] }
  end

  def self.points_by_id(teams)
    ids = teams.map(&:id)
    totals = ids.index_with(0)
    pauses = GamePause.all.to_a

    Zone::Claim.where(team_id: ids)
               .includes(:submission, stealing_claim: :submission, zone: [ :challenge, :claims ])
               .each { |claim| totals[claim.team_id] += claim.points(pauses:) }

    Submission.approved.general.where(team_id: ids).includes(:challenge, zone: :challenge).each do |sub|
      ch = sub.effective_challenge
      totals[sub.team_id] += (ch&.live_event? || ch&.graded_at_closing?) ? 0 : ch.value
    end

    PointAdjustment.where(team_id: ids).group(:team_id).sum(:amount).each { |team_id, amount| totals[team_id] += amount }
    totals
  end

  def pending_zones
    Zone.pending.joins(:submissions)
               .where(submissions: { team_id: id, status: Submission.statuses[:pending] })
               .distinct.includes(:challenge)
  end

  def average_location
    last_airtag_ping = location_pings.airtag.order(:pinged_at).last
    recent_browser_pings = location_pings.browser.where("pinged_at > #{5.minutes.ago.iso8601}")
    pings = [ *last_airtag_ping, *recent_browser_pings ]

    average_latitude = pings.reduce(0) { |acc, p| acc + p.latitude } / pings.size
    average_longitude = pings.reduce(0) { |acc, p| acc + p.longitude } / pings.size

    [ average_latitude, average_longitude ]
  end

  def last_location_ping
    return unless airtag_slug.present?
    location_pings.airtag.order(:pinged_at).last
  end

  def best_location_ping
    if force_geolocation?
      return location_pings.browser.order(:pinged_at).last
    end

    airtag = last_location_ping
    return airtag unless airtag

    browser = location_pings.browser.where(pinged_at: 1.minute.ago..).order(:pinged_at).last
    return airtag unless browser
    return airtag if airtag.pinged_at >= browser.pinged_at

    distance = Math.sqrt((browser.latitude - airtag.latitude) ** 2 + (browser.longitude - airtag.longitude) ** 2)
    distance < LocationPing::MAX_BROWSER_SUPPLEMENT_DISTANCE ? browser : airtag
  end

  def current_zone
    ping = best_location_ping
    return unless ping

    Zone.from_location_ping(ping)
  end

  def avatar_url
    house_color = house.color.slice(1..)
    avatar.present? ? Rails.application.routes.url_helpers.rails_blob_path(avatar, only_path: true) : "https://placehold.co/500/#{house_color}/white?text=#{number}"
  end

  def check_in_deadline
    setting = GameSetting.instance
    return nil unless setting.game_started? && setting.game_started_at.present? && setting.check_in_interval_hours > 0
    return nil if setting.read_only? || setting.night_mode?

    last = check_ins.where(mock: false).order(:created_at).last
    base = last&.created_at || setting.game_started_at
    base + setting.check_in_interval_hours.hours
  end

  def check_in_required?
    dl = check_in_deadline
    dl.present? && Time.current >= dl
  end

  def minutes_until_check_in_deadline
    dl = check_in_deadline
    return nil unless dl
    ((dl - Time.current) / 60).ceil
  end
end
