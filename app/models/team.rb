# == Schema Information
#
# Table name: teams
# Database name: primary
#
#  id             :bigint           not null, primary key
#  airtag_slug    :string
#  last_synced_at :datetime
#  name           :string
#  number         :integer          not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  captain_id     :bigint
#  house_id       :bigint           not null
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

  has_one_attached :avatar

  validates :number, presence: true, uniqueness: { scope: :house_id }
  validates :airtag_slug, uniqueness: { allow_blank: true }
  validates :name, length: { maximum: 25 }, allow_blank: true

  before_validation do
    self[:name] = ActionController::Base.helpers.strip_tags(self[:name]).strip.presence
  end

  def name
    self[:name].presence || "#{house.name} #{number}"
  end

  def custom_name?
    self[:name].present?
  end

  def points
    claims.sum(&:points) + submissions.approved.general.sum { |sub| sub.effective_challenge.value }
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

  def current_zone
    ping = last_location_ping
    return unless ping

    Zone.from_location_ping(ping)
  end

  def avatar_url
    house_color = house.color.slice(1..)
    avatar.present? ? Rails.application.routes.url_helpers.rails_blob_path(avatar, only_path: true) : "https://placehold.co/500/#{house_color}/white?text=#{number}"
  end
end
