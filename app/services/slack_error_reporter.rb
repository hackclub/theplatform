# frozen_string_literal: true

# Rails error subscriber that posts uncaught exceptions to Slack.
# Registered via Rails.error.subscribe — see config/initializers/slack.rb.
#
# Slack failures are always rescued so they never mask the original error.
class SlackErrorReporter
  MAX_BACKTRACE_LINES = 10

  def report(error, handled:, severity:, context:, source: nil)
    return if ENV["SLACK_ERROR_CHANNEL"].blank?

    post_to_slack(error, handled:, severity:, context:, source:)
  rescue StandardError => e
    Rails.logger.error("SlackErrorReporter: failed to post to Slack: #{e.class}: #{e.message}")
  end

  private

  def post_to_slack(error, handled:, severity:, context:, source:)
    client = Slack::Web::Client.new
    client.chat_postMessage(
      channel: ENV["SLACK_ERROR_CHANNEL"],
      text: summary_text(error, handled:, severity:),
      blocks: build_blocks(error, handled:, severity:, context:, source:)
    )
  rescue Slack::Web::Api::Errors::SlackError, Faraday::Error => e
    Rails.logger.error("SlackErrorReporter: Slack API error: #{e.class}: #{e.message}")
  end

  def summary_text(error, handled:, severity:, **)
    tag = handled ? ":warning: Handled" : ":red_circle: Unhandled"
    "#{tag} exception (#{severity}): #{error.class}: #{error.message}"
  end

  def build_blocks(error, handled:, severity:, context:, source:)
    tag = handled ? ":warning: Handled" : ":red_circle: *Unhandled*"
    env = Rails.env

    blocks = [
      {
        type: "header",
        text: { type: "plain_text", text: "#{handled ? '⚠️' : '🔴'} #{error.class}", emoji: true }
      },
      {
        type: "section",
        fields: [
          { type: "mrkdwn", text: "*Severity:*\n#{severity}" },
          { type: "mrkdwn", text: "*Handled:*\n#{tag}" },
          { type: "mrkdwn", text: "*Environment:*\n#{env}" },
          { type: "mrkdwn", text: "*Source:*\n#{source || 'unknown'}" }
        ]
      },
      {
        type: "section",
        text: { type: "mrkdwn", text: "*Message:*\n```#{truncate(error.message, 2900)}```" }
      }
    ]

    backtrace = format_backtrace(error)
    if backtrace.present?
      blocks << {
        type: "section",
        text: { type: "mrkdwn", text: "*Backtrace:*\n```#{backtrace}```" }
      }
    end

    context_text = format_context(context)
    if context_text.present?
      blocks << {
        type: "section",
        text: { type: "mrkdwn", text: "*Context:*\n```#{context_text}```" }
      }
    end

    logs = defined?(RequestLogBuffer) ? RequestLogBuffer.recent : []
    if logs.any?
      blocks << {
        type: "section",
        text: { type: "mrkdwn", text: "*Recent logs:*\n```#{truncate(logs.join("\n"), 2900)}```" }
      }
    end

    blocks
  end

  def format_backtrace(error)
    return "" if error.backtrace.blank?

    app_root = Rails.root.to_s
    lines = error.backtrace
      .first(MAX_BACKTRACE_LINES * 3)
      .map { |l| l.sub(app_root + "/", "") }
      .first(MAX_BACKTRACE_LINES)

    truncate(lines.join("\n"), 2900)
  end

  def format_context(context)
    return "" if context.blank?

    context
      .except(:__rails_error_reporter_source)
      .map { |k, v| "#{k}: #{v}" }
      .join("\n")
      .then { |s| truncate(s, 900) }
  end

  def truncate(str, max)
    str.length > max ? "#{str[0, max]}…" : str
  end
end
