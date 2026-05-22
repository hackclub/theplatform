# frozen_string_literal: true

# Thread-local ring buffer that captures recent log lines. SlackErrorReporter
# reads from it to include context before an error. Each request and job clears
# the buffer so logs are always scoped to the current unit of work.
module RequestLogBuffer
  CAPACITY = 30

  def self.append(line)
    clean = line.to_s.gsub(/\e\[[0-9;]*m/, "").strip
    return if clean.empty?
    buf = (Thread.current[:request_log_buffer] ||= [])
    buf << clean
    buf.shift if buf.size > CAPACITY
  rescue
  end

  def self.recent
    (Thread.current[:request_log_buffer] || []).dup
  rescue
    []
  end

  def self.clear!
    Thread.current[:request_log_buffer] = []
  rescue
  end
end

ActiveSupport::Notifications.subscribe("start_processing.action_controller") { RequestLogBuffer.clear! }
ActiveSupport::Notifications.subscribe("perform_start.active_job") { RequestLogBuffer.clear! }

Rails.application.config.after_initialize do
  device = Object.new
  device.define_singleton_method(:write) { |msg| RequestLogBuffer.append(msg); msg.to_s.length }
  device.define_singleton_method(:close) { }
  device.define_singleton_method(:flush) { }
  device.define_singleton_method(:sync=) { |_| }

  buf_logger = ::Logger.new(device)
  buf_logger.formatter = ->(sev, _, _, msg) { "[#{sev[0]}] #{msg}\n" }

  if Rails.logger.respond_to?(:broadcast_to)
    Rails.logger.broadcast_to(buf_logger)
  else
    Rails.logger.extend(ActiveSupport::Logger.broadcast(buf_logger))
  end
rescue => e
  Rails.logger.warn("RequestLogBuffer setup failed: #{e.class}: #{e.message}")
end
