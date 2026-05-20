Slack.configure do |config|
  config.token = ENV["SLACK_BOT_TOKEN"]
end

Rails.error.subscribe(SlackErrorReporter.new)
