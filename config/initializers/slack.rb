Slack.configure do |config|
  config.token = ENV["SLACK_BOT_TOKEN"]
end

Rails.application.config.after_initialize do
  Rails.error.subscribe(SlackErrorReporter.new)
end
