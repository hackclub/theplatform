class ScheduleController < ApplicationController
  def index
    setting = GameSetting.instance
    event_start = setting.event_start_date
    event_end   = setting.event_end_date

    raw_date = params[:date].present? ? Date.parse(params[:date]) : Date.current
    @date    = (event_start && event_end) ? raw_date.clamp(event_start, event_end) : raw_date
    @is_today = @date == Date.current
    @at_start = event_start.present? && @date <= event_start
    @at_end   = event_end.present? && @date >= event_end
    @events = GoogleCalendarService.events_for_date(@date)
    @all_day_events = @events.select(&:all_day)
    @timed_events   = @events.reject(&:all_day)
    @next_event = next_upcoming_event
    @calendar_configured = GoogleCalendarService.configured?
  rescue Date::Error
    redirect_to schedule_path
  end

  private

  def next_upcoming_event
    return nil unless @is_today
    now = Time.current
    @timed_events.select { |e| e.end_time > now }.min_by(&:start_time)
  end
end
