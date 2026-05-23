# frozen_string_literal: true

# Fetches a Slack user's profile (display name + avatar) and caches the
# result on the User record. Falls back gracefully if Slack is unreachable
# or the user has no slack_id.
class SlackProfileService
  STALE_AFTER = 24.hours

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
      preferred_name:  pick_preferred_name(profile),
      avatar_url:      pick_avatar(profile),
      slack_synced_at: Time.current
    )
    @user
  rescue Slack::Web::Api::Errors::SlackError, Faraday::Error => e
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
    client = Slack::Web::Client.new
    response = client.users_info(user: @user.slack_id)
    response&.user&.profile
  end

  # Slack's display_name is the user's preferred handle (empty when unset).
  # Fall back to real_name, then first_name.
  def pick_preferred_name(profile)
    [ profile.display_name, profile.real_name, profile.first_name ]
      .map { |v| v.to_s.strip }
      .find { |v| !v.empty? }
  end

  # Prefer a mid-size image. Slack always returns at least image_192.
  def pick_avatar(profile)
    profile.image_192 || profile.image_72 || profile.image_512 || profile.image_original
  end
end
