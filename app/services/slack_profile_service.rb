# frozen_string_literal: true

# Fetches a Slack user's profile (display name + avatar) from Cachet and caches
# the result on the User record. Falls back gracefully if Cachet is unreachable
# or the user has no slack_id.
class SlackProfileService
  STALE_AFTER = 24.hours
  CACHET_URL = "https://cachet.hackclub.com"

  def initialize(user)
    @user = user
  end

  # Sync if we've never synced, or the cache is stale. Pass force: true
  # to bypass the freshness check.
  def sync(force: false)
    return @user if @user.slack_id.blank?
    return @user if !force && fresh?

    profile = fetch_profile
    return @user unless profile

    @user.update!(
      preferred_name:  pick_preferred_name(profile) || @user.preferred_name,
      avatar_url:      profile["imageUrl"].presence || @user.avatar_url,
      slack_synced_at: Time.current
    )
    @user
  rescue Faraday::Error => e
    Rails.logger.warn("SlackProfileService: #{e.class}: #{e.message}")
    @user
  end

  # Look up a user by email to find their Slack ID, then sync their profile.
  # No-op if the user already has a slack_id or has no email.
  def self.enrich_from_email(user)
    return user if user.slack_id.present? || user.email.blank?

    client = Slack::Web::Client.new
    response = client.users_lookupByEmail(email: user.email)
    slack_user = response&.user
    return user unless slack_user

    user.update!(slack_id: slack_user.id)
    new(user).sync(force: true)
  rescue Slack::Web::Api::Errors::SlackError, Faraday::Error => e
    Rails.logger.warn("SlackProfileService.enrich_from_email: #{e.class}: #{e.message}")
    user
  end

  private

  def fresh?
    @user.slack_synced_at.present? && @user.slack_synced_at > STALE_AFTER.ago
  end

  def fetch_profile
    conn = Faraday.new(url: CACHET_URL) do |f|
      f.options.timeout = 3
      f.options.open_timeout = 2
      f.response :json
      f.response :raise_error
    end
    response = conn.get("/users/#{ERB::Util.url_encode(@user.slack_id)}")
    # cachet answers 202 with a placeholder while it fetches an unknown user
    response.body if response.status == 200
  end

  def pick_preferred_name(profile)
    [ profile["displayName"], profile["realName"] ]
      .map { |v| v.to_s.strip }
      .find { |v| !v.empty? }
  end
end
