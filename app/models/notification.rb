# == Schema Information
#
# Table name: notifications
# Database name: primary
#
#  id              :bigint           not null, primary key
#  link            :string
#  message         :string           not null
#  notifiable_type :string
#  read            :boolean          default(FALSE), not null
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  notifiable_id   :bigint
#  user_id         :bigint           not null
#
# Indexes
#
#  index_notifications_on_notifiable  (notifiable_type,notifiable_id)
#  index_notifications_on_user_id     (user_id)
#
class Notification < ApplicationRecord
  belongs_to :user, required: true
  belongs_to :notifiable, polymorphic: true, optional: true

  def self.alerts_channel_id
    GameSetting.instance.slack_alerts_channel_id.presence
  end

  scope :unread, -> { where(read: false) }

  validate :unique_notification, if: -> { notifiable_changed? || message_changed? }

  after_create_commit :notify_slack

  def display_hash(notifiable: false)
    hash = self.as_json.slice("id", "message", "notifiable_type", "notifiable_id", "read", "created_at")

    if notifiable
      hash["notifiable"] = self.notifiable&.display_hash
    end

    hash
  end

  def mark_read
    update!(read: true)
  end

  def self.send_slack_message(channel, message)
    client = Slack::Web::Client.new
    client.chat_postMessage(channel:, text: message)
  end

  private

  def notify_slack
    return if user.slack_id.nil?

    message_with_link = "#{message}\n#{"<#{absolute_link(link)}|See more on the platform>" if link.present?}"
    Notification.send_slack_message(user.slack_id, message_with_link)
  end

  def absolute_link(url)
    base = ENV.fetch("APP_URL", nil)
    return url if base.blank?

    uri = URI.parse(url)
    base_uri = URI.parse(base)
    uri.scheme = base_uri.scheme
    uri.host   = base_uri.host
    uri.port   = base_uri.port
    uri.to_s
  rescue URI::InvalidURIError
    url
  end

  def unique_notification
    if Notification.where(notifiable:, message:, user:).exists?
      errors.add(:base, "This notification already exists")
    end
  end
end
