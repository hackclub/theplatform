module ScheduleHelper
  HOUR_PX   = 80
  DAY_HEIGHT = HOUR_PX * 24

  def fmt_time(t)
    t.min == 0 ? t.strftime("%-I%p").downcase : t.strftime("%-I:%M%p").downcase
  end

  def fmt_event_time(event)
    if event.all_day
      "All day"
    elsif event.start_time.to_date != event.end_time.to_date
      "#{fmt_time(event.start_time)} – #{fmt_time(event.end_time)} #{event.end_time.strftime('%b %-d')}"
    else
      "#{fmt_time(event.start_time)} – #{fmt_time(event.end_time)}"
    end
  end
end
