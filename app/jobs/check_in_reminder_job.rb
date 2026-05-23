class CheckInReminderJob < ApplicationJob
  queue_as :default

  THRESHOLDS = [ 20, 10, 5 ].freeze
  BLOCKED_REPEAT_INTERVAL = 15.minutes

  def perform
    setting = GameSetting.instance
    return unless setting.game_started? && setting.game_started_at.present? && setting.check_in_interval_hours > 0

    Team.includes(:users, :check_ins).find_each do |team|
      next if team.users.none?(&:slack_id?)

      deadline = team.check_in_deadline
      next unless deadline

      minutes_remaining = ((deadline - Time.current) / 60.0).ceil

      if minutes_remaining <= 0
        notify_blocked(team, deadline)
      else
        THRESHOLDS.each do |threshold|
          notify_approaching(team, deadline, threshold) if minutes_remaining <= threshold
        end
      end
    end
  end

  def self.approaching_message(team_name, threshold)
    "Hey! Your team *#{team_name}* needs to submit a check-in photo in *#{threshold} minutes*. " \
    "Open the platform and snap a group photo together!"
  end

  def self.blocked_message(team_name)
    "Your team *#{team_name}* is overdue for a check-in! " \
    "Head to the platform and submit a group photo to keep playing."
  end

  private

  def notify_approaching(team, deadline, threshold)
    cache_key = "checkin_reminder:#{team.id}:#{deadline.to_i}:#{threshold}"
    return if Rails.cache.exist?(cache_key)

    Rails.cache.write(cache_key, true, expires_in: deadline - Time.current + 1.hour)
    send_to_team(team, self.class.approaching_message(team.name, threshold))
  end

  def notify_blocked(team, deadline)
    initial_key = "checkin_reminder:#{team.id}:#{deadline.to_i}:blocked"
    unless Rails.cache.exist?(initial_key)
      Rails.cache.write(initial_key, true, expires_in: 24.hours)
      send_to_team(team, self.class.blocked_message(team.name))
      return
    end

    repeat_bucket = (Time.current.to_i / BLOCKED_REPEAT_INTERVAL.to_i).floor
    repeat_key = "checkin_blocked_repeat:#{team.id}:#{repeat_bucket}"
    return if Rails.cache.exist?(repeat_key)

    Rails.cache.write(repeat_key, true, expires_in: BLOCKED_REPEAT_INTERVAL + 5.minutes)
    send_to_team(team, self.class.blocked_message(team.name))
  end

  def send_to_team(team, message)
    client = Slack::Web::Client.new
    team.users.each do |user|
      next unless user.slack_id.present?
      client.chat_postMessage(channel: user.slack_id, text: message)
    rescue Slack::Web::Api::Errors::SlackError => e
      Rails.logger.warn("CheckInReminderJob: Slack error for user #{user.id}: #{e.message}")
    end
  end
end
