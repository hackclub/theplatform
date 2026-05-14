class ScheduleController < ApplicationController
  EVENT_START = Date.new(2026, 5, 22)
  EVENT_END   = Date.new(2026, 5, 24)

  def index
    raw_date = params[:date].present? ? Date.parse(params[:date]) : Date.current
    @date    = raw_date.clamp(EVENT_START, EVENT_END)
    @is_today = @date == Date.current
    @at_start = @date <= EVENT_START
    @at_end   = @date >= EVENT_END
    @events = GoogleCalendarService.events_for_date(@date)
    @all_day_events = @events.select(&:all_day)
    @timed_events   = @events.reject(&:all_day)
    @next_event = next_upcoming_event
    @calendar_configured = GoogleCalendarService.configured?
  rescue Date::Error, ArgumentError
    redirect_to schedule_path
  end

  private

  def next_upcoming_event
    return nil unless @is_today
    now = Time.current
    @timed_events.select { |e| e.end_time > now }.min_by(&:start_time)
  end
end
