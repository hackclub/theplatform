require "cgi"

class GoogleCalendarService
  HOUR_PX   = 80
  CACHE_TTL = 30.seconds

  EVENT_COLOR = "#fbbf24"

  CalendarEvent = Struct.new(
    :title, :description, :location, :start_time, :end_time,
    :all_day, :color, :top_px, :height_px, :maps_url,
    keyword_init: true
  )

  def self.configured?
    ENV["GOOGLE_CALENDAR_ID"].present? && ENV["GOOGLE_CALENDAR_API_KEY"].present?
  end

  def self.events_for_date(date = Date.current)
    Rails.cache.fetch("gcal_events_#{date.iso8601}", expires_in: CACHE_TTL) do
      fetch_events(date)
    end
  end

  private_class_method def self.fetch_events(date)
    return [] unless configured?

    tz       = Time.zone
    time_min = tz.local(date.year, date.month, date.day, 0, 0, 0).iso8601
    time_max = tz.local(date.year, date.month, date.day, 23, 59, 59).iso8601

    conn = Faraday.new(url: "https://www.googleapis.com/calendar/v3") do |f|
      f.options.timeout = 10
    end

    response = conn.get(
      "calendars/#{CGI.escape(ENV["GOOGLE_CALENDAR_ID"])}/events",
      key:          ENV["GOOGLE_CALENDAR_API_KEY"],
      timeMin:      time_min,
      timeMax:      time_max,
      orderBy:      "startTime",
      singleEvents: true,
      maxResults:   100
    )

    unless response.success?
      Rails.logger.error "GoogleCalendarService: HTTP #{response.status} — #{response.body.truncate(500)}"
      return []
    end

    (JSON.parse(response.body)["items"] || [])
      .map { |item| build_event(item, date) }
      .compact
      .sort_by(&:start_time)
  rescue => e
    Rails.logger.error "GoogleCalendarService: #{e.class}: #{e.message}"
    []
  end

  private_class_method def self.build_event(item, date)
    all_day  = item["start"]["dateTime"].nil?
    start_dt = parse_gcal_time(item["start"])
    end_dt   = parse_gcal_time(item["end"])
    return nil unless start_dt && end_dt

    tz        = Time.zone
    day_start = tz.local(date.year, date.month, date.day, 0, 0, 0)
    day_end   = tz.local(date.year, date.month, date.day, 23, 59, 59)
    clamped_start = [ start_dt, day_start ].max
    clamped_end   = [ end_dt,   day_end   ].min

    # seconds → pixels: 3600s = HOUR_PX px
    top_px    = ((minutes_since_midnight(clamped_start) * HOUR_PX) / 60.0).round + 2
    height_px = [ (((clamped_end - clamped_start) * HOUR_PX) / 3600.0).round - 4, 32 ].max

    location = item["location"].presence
    maps_url = location ? "https://maps.google.com/?q=#{CGI.escape(location)}" : nil
    color    = EVENT_COLOR

    CalendarEvent.new(
      title:       item["summary"].presence || "(No title)",
      description: item["description"].presence,
      location:    location,
      start_time:  start_dt,
      end_time:    end_dt,
      all_day:     all_day,
      color:       color,
      top_px:      top_px,
      height_px:   height_px,
      maps_url:    maps_url
    )
  end

  private_class_method def self.parse_gcal_time(hash)
    return nil unless hash
    if (dt = hash["dateTime"])
      Time.parse(dt).in_time_zone(Time.zone)
    elsif (d = hash["date"])
      Time.zone.parse(d)
    end
  rescue ArgumentError, TypeError
    nil
  end

  private_class_method def self.minutes_since_midnight(time)
    time.hour * 60 + time.min
  end
end
