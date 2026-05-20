ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require "ostruct"

module ActiveSupport
  class TestCase
    parallelize(workers: :number_of_processors)
    fixtures :all

    # Route URL helpers (used in model callbacks) need a host configured.
    Rails.application.routes.default_url_options[:host] = "test.example.com"

    # Prevent any real Slack API calls from firing during tests. All test users
    # have no slack_id so Notification#notify_slack returns early, but the
    # ALERTS_CHANNEL_ID path in LocationPing calls send_slack_message directly.
    setup do
      Notification.singleton_class.prepend(Module.new do
        def send_slack_message(_channel, _message) = nil
      end) unless Notification.singleton_class.ancestors.any? { |a| a.instance_variable_get(:@_slack_stubbed) }
      Notification.singleton_class.instance_variable_set(:@_slack_stubbed, true)
    end

    # ── Submission helpers ────────────────────────────────────────────────────

    # Create an approved submission bypassing media validation. Use when you
    # need a valid submission for Zone::Claim creation, not when testing
    # submission validations themselves.
    def build_approved_submission(zone:, team:, user:, reviewed_at: 1.hour.ago)
      sub = Submission.new(zone: zone, team: team, user: user, status: :approved)
      sub.save!(validate: false)
      sub.update_column(:reviewed_at, reviewed_at)
      sub
    end

    # Create a pending submission with no media (bypasses validations).
    # Pass `with_media: true` to also attach a small blob so that model
    # validations pass and `update!` can be used to trigger callbacks.
    def build_pending_submission(zone: nil, challenge: nil, team:, user:, with_media: false)
      sub = Submission.new(zone: zone, challenge: challenge, team: team, user: user, status: :pending)
      sub.save!(validate: false)
      attach_media(sub) if with_media
      sub
    end

    def build_approved_general_submission(challenge:, team:, user:, reviewed_at: 1.hour.ago)
      sub = Submission.new(challenge: challenge, team: team, user: user, status: :approved)
      sub.save!(validate: false)
      sub.update_column(:reviewed_at, reviewed_at)
      sub
    end

    # Attach a minimal valid media blob so media presence validation passes.
    def attach_media(submission, content: "fake image data", filename: "test.jpg", content_type: "image/jpeg")
      submission.media.attach(
        io: StringIO.new(content),
        filename: filename,
        content_type: content_type
      )
    end

    # ── Zone::Claim helpers ───────────────────────────────────────────────────

    # Create a Zone::Claim bypassing validations (useful when setting up state
    # for points/stealing tests). Skips after_create_commit so no notifications
    # are created — use Zone::Claim.create! directly for callback tests.
    def build_claim(zone:, team:, submission:, stealing_claim: nil)
      claim = Zone::Claim.new(zone: zone, team: team, submission: submission, stealing_claim: stealing_claim)
      claim.save!(validate: false)
      claim
    end
  end
end
