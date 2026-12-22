# frozen_string_literal: true

# == Schema Information
#
# Table name: users
# Database name: primary
#
#  id                    :bigint           not null, primary key
#  avatar_url            :string
#  bypass_location_modal :boolean          default(FALSE), not null
#  email                 :string
#  game_authorized_at    :datetime
#  hca_access_token      :text
#  last_synced_at        :datetime
#  name                  :string
#  phone_number          :string
#  preferred_name        :string
#  role                  :string           default("member"), not null
#  slack_synced_at       :datetime
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  airtable_id           :string
#  hca_id                :string
#  slack_id              :string
#  team_id               :bigint
#
# Indexes
#
#  index_users_on_airtable_id  (airtable_id) UNIQUE
#  index_users_on_hca_id       (hca_id) UNIQUE
#  index_users_on_team_id      (team_id)
#
# Foreign Keys
#
#  fk_rails_...  (team_id => teams.id)
#
class User < ApplicationRecord
  has_paper_trail
  include PublicIdentifiable
  set_public_id_prefix :usr

  belongs_to :team, optional: true
  has_one :house, through: :team
  has_many :challenges, foreign_key: :user_id, dependent: :nullify
  has_many :submissions, dependent: :nullify
  has_many :location_pings
  has_one :last_location_ping, -> { order(id: :desc) }, class_name: "LocationPing"

  has_one :captain_team, class_name: "Team", foreign_key: :captain_id, inverse_of: :captain
  has_one :head_house, class_name: "House", foreign_key: :head_of_house_id, inverse_of: :head_of_house

  scope :admins, -> { where(role: "admin") }

  validates :hca_id, uniqueness: { allow_nil: true }
  encrypts :hca_access_token

  def self.find_or_create_from_omniauth(auth)
    hca_id = auth.uid
    raise "Missing HCA user ID from authentication" if hca_id.blank?

    slack_id = auth.info.slack_id.presence
    user = find_by(hca_id:) || find_by(email: auth.info.email) ||
           (slack_id && find_by(slack_id:)) || new
    user.hca_id           = hca_id
    user.email            = auth.info.email           if auth.info.email.present?
    user.name             = auth.info.name            if auth.info.name.present?
    user.hca_access_token = auth.credentials.token    if auth.credentials&.token.present?
    user.slack_id         = auth.info.slack_id        if auth.info.slack_id.present?
    user.save!
    user
  end

  def hca_profile(access_token) = HCAService.new(access_token).me

  def airtable_user
    @airtable_user ||= AirtableUser.find_by(email: email)
  end

  def admin?
    return true if role == "admin"

    @allowed_email = [ email, AllowedEmail.allows?(email) ] unless @allowed_email&.first == email
    @allowed_email.last
  end

  def game_authorized?
    game_authorized_at.present? || AllowedEmail.allows?(email)
  end

  def stub?
    hca_access_token.blank?
  end

  def house
    team&.house
  end

  # ── Display helpers ───────────────────────────────────────────
  # What we should call the user — their Slack display name when set,
  # otherwise the OAuth-provided full name.
  def display_name
    preferred_name.presence || name.presence || "Player"
  end

  # First character of the display name, for the letter-avatar fallback.
  def display_initial
    display_name.to_s.first&.upcase || "?"
  end

  # Refresh cached Slack profile (avatar + preferred name). Safe to call
  # on every request — only hits Slack when the cache is stale.
  def sync_slack_profile!(force: false)
    SlackProfileService.new(self).sync(force: force)
  end


  def far_from_team?
    ping = association(:last_location_ping).loaded? ? last_location_ping : location_pings.order(id: :desc).first
    ping&.far_from_team?
  end
end
