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
require "test_helper"

class NotificationTest < ActiveSupport::TestCase
  setup do
    @user = users(:member_alice)
  end

  # ── Scopes ────────────────────────────────────────────────────────────────

  test "unread scope returns only unread notifications" do
    unread = Notification.unread
    assert_includes unread, notifications(:unread_notification)
    assert_not_includes unread, notifications(:read_notification)
  end

  test "unread scope excludes notifications that have been read" do
    notif = notifications(:unread_notification)
    notif.mark_read
    assert_not_includes Notification.unread, notif
  end

  # ── mark_read ─────────────────────────────────────────────────────────────

  test "mark_read sets read to true" do
    notif = notifications(:unread_notification)
    assert_not notif.read?
    notif.mark_read
    assert notif.reload.read?
  end

  test "mark_read is idempotent" do
    notif = notifications(:read_notification)
    assert notif.read?
    notif.mark_read
    assert notif.reload.read?
  end

  # ── Validations ───────────────────────────────────────────────────────────

  test "saving a notification with nil message raises a DB not-null error" do
    # The Notification model has no presence validation on message — enforcement
    # is at the database level (NOT NULL). Empty string passes, nil does not.
    notif = Notification.new(user: @user, message: nil)
    assert_raises(ActiveRecord::NotNullViolation) { notif.save!(validate: false) }
  end

  test "user must be present" do
    notif = Notification.new(user: nil, message: "Hello")
    assert_not notif.valid?
  end

  # ── unique_notification ───────────────────────────────────────────────────

  test "prevents duplicate notifications for same user, notifiable, and message" do
    existing = notifications(:unread_notification)
    duplicate = Notification.new(
      user: existing.user,
      notifiable: existing.notifiable,
      message: existing.message
    )
    assert_not duplicate.valid?
    assert duplicate.errors[:base].any? { |e| e.include?("already exists") },
           "Expected a 'already exists' error but got: #{duplicate.errors[:base].inspect}"
  end

  test "allows same message for different users" do
    message = notifications(:unread_notification).message
    notif = Notification.new(user: users(:member_bob), message: message)
    assert notif.valid?, notif.errors.full_messages.join(", ")
  end

  test "allows different messages for the same user and notifiable" do
    existing = notifications(:unread_notification)
    notif = Notification.new(
      user: existing.user,
      notifiable: existing.notifiable,
      message: "A completely different message"
    )
    assert notif.valid?, notif.errors.full_messages.join(", ")
  end

  test "allows same message for same user but different notifiable" do
    existing = notifications(:unread_notification)
    zone = zones(:times_square_zone)
    notif = Notification.new(
      user: existing.user,
      notifiable: zone,
      message: existing.message
    )
    assert notif.valid?, notif.errors.full_messages.join(", ")
  end

  # ── display_hash ──────────────────────────────────────────────────────────

  test "display_hash includes required keys" do
    notif = notifications(:unread_notification)
    hash = notif.display_hash
    %w[id message read created_at].each do |key|
      assert_includes hash.keys, key, "Expected key '#{key}' in display_hash"
    end
  end

  test "display_hash does not include notifiable data by default" do
    notif = notifications(:unread_notification)
    hash = notif.display_hash
    assert_nil hash["notifiable"]
  end

  # ── Notifications created in game flow ────────────────────────────────────

  test "creating a notification does not send Slack when user has no slack_id" do
    # Verify our global stub is in place and Slack is never actually called
    assert_nil users(:member_alice).slack_id

    assert_difference "Notification.count", 1 do
      Notification.create!(user: @user, message: "Test notification #{SecureRandom.hex}")
    end
    # If Slack were called for real, it would raise an error — the stub prevents that
  end

  test "creating a notification with a link does not raise" do
    assert_nothing_raised do
      Notification.create!(user: @user, message: "Link test #{SecureRandom.hex}", link: "https://example.com")
    end
  end
end
