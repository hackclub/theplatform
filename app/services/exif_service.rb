require "exifr/jpeg"
require "exifr/tiff"
require "mini_magick"
require "open3"
require "json"

class ExifService
  EXIFR_TYPES = %w[image/jpeg image/jpg image/tiff].freeze

  def self.extract(blob)
    blob.open do |tempfile|
      if blob.content_type.start_with?("video/")
        return from_ffprobe(tempfile.path)
      end

      if EXIFR_TYPES.include?(blob.content_type)
        result = from_exifr(blob.content_type, tempfile.path)
        return result if result[:gps_latitude] || result[:model] || result[:make]
      end

      from_mini_magick(tempfile.path)
    end
  rescue => e
    { error: e.message }
  end

  private

  def self.from_ffprobe(path)
    out, status = Open3.capture2e(
      "ffprobe", "-v", "quiet",
      "-print_format", "json",
      "-show_format", "-show_streams",
      path
    )
    return { error: "ffprobe failed" } unless status.success?

    data          = JSON.parse(out)
    fmt           = data["format"] || {}
    tags          = fmt["tags"] || {}
    streams       = data["streams"] || []
    video_stream  = streams.find { |s| s["codec_type"] == "video" } || {}
    audio_stream  = streams.find { |s| s["codec_type"] == "audio" }

    result = {}
    result[:width]    = video_stream["width"]
    result[:height]   = video_stream["height"]
    result[:duration] = fmt["duration"]&.to_f&.then { |d| "#{d.round(1)}s" }
    result[:software] = tags["encoder"].presence || tags["com.apple.quicktime.software"].presence

    # Creation time — try Apple quicktime tag first, then standard
    result[:date_time] = tags["com.apple.quicktime.creationdate"].presence ||
                         tags["creation_time"].presence

    # Video codec
    result[:make]  = tags["com.apple.quicktime.make"].presence
    result[:model] = tags["com.apple.quicktime.model"].presence

    # GPS — iPhone stores ISO 6709 in a format tag
    gps_raw = tags["com.apple.quicktime.location.ISO6709"].presence ||
              tags["location"].presence ||
              tags["location-eng"].presence
    if gps_raw
      lat, lng = parse_iso6709(gps_raw)
      if lat && lng
        result[:gps_latitude]  = lat
        result[:gps_longitude] = lng
      end
    end

    result.compact.presence || { error: "No metadata found in video" }
  rescue JSON::ParserError, Errno::ENOENT => e
    { error: "ffprobe: #{e.message}" }
  end

  def self.from_exifr(content_type, path)
    exif = content_type.include?("tiff") ? EXIFR::TIFF.new(path) : EXIFR::JPEG.new(path)
    return from_mini_magick(path) unless exif.exif?

    {
      make:          exif.make,
      model:         exif.model,
      date_time:     exif.date_time&.to_s,
      width:         exif.width,
      height:        exif.height,
      gps_latitude:  exif.gps&.latitude,
      gps_longitude: exif.gps&.longitude,
      exposure_time: exif.exposure_time&.to_s,
      f_number:      exif.f_number&.to_f,
      iso:           exif.iso_speed_ratings,
      focal_length:  exif.focal_length&.to_s,
      flash:         exif.flash&.to_s,
      software:      exif.software,
      orientation:   exif.orientation&.to_i
    }.compact
  end

  def self.from_mini_magick(path)
    image = MiniMagick::Image.open(path)
    raw   = image.data["image"]
    raw   = raw.first if raw.is_a?(Array)
    props = raw&.dig("properties") || {}

    result = { width: image.width, height: image.height }

    result[:make]     = props["exif:Make"].presence
    result[:model]    = props["exif:Model"].presence
    result[:software] = props["exif:Software"].presence ||
                        props["png:software"].presence

    # Date — EXIF preferred, then XMP, then PNG text chunk
    result[:date_time] = props["exif:DateTimeOriginal"].presence ||
                         props["exif:DateTime"].presence ||
                         props["xmp:CreateDate"].presence ||
                         props["xmp:ModifyDate"].presence ||
                         props["png:creation time"].presence

    # GPS
    lat = parse_gps_dms(props["exif:GPSLatitude"])
    lng = parse_gps_dms(props["exif:GPSLongitude"])
    if lat && lng
      result[:gps_latitude]  = props["exif:GPSLatitudeRef"]  == "S" ? -lat : lat
      result[:gps_longitude] = props["exif:GPSLongitudeRef"] == "W" ? -lng : lng
    end

    # Camera settings
    result[:exposure_time] = props["exif:ExposureTime"].presence
    result[:f_number]      = parse_rational(props["exif:FNumber"])&.then { |v| v.round(1) }
    result[:iso]           = props["exif:ISOSpeedRatings"].presence&.to_i
    result[:focal_length]  = props["exif:FocalLength"].presence
    result[:flash]         = props["exif:Flash"].presence
    result[:orientation]   = props["exif:Orientation"].presence&.to_i

    result.compact.presence || { error: "No metadata found" }
  rescue => e
    { error: "MiniMagick: #{e.message}" }
  end

  # ISO 6709 annex H string: "+37.7749-122.4194+010.000/" → [lat, lng]
  def self.parse_iso6709(str)
    return nil if str.blank?
    # Match sign+digits(.digits)? repeated for lat then lng
    match = str.match(/\A([+-]\d+(?:\.\d+)?)([+-]\d+(?:\.\d+)?)/)
    return nil unless match
    [ match[1].to_f, match[2].to_f ]
  rescue
    nil
  end

  # Parse GPS DMS string from ImageMagick: "37/1, 46/1, 2945/100" → decimal degrees
  def self.parse_gps_dms(str)
    return nil if str.blank?
    parts = str.split(",").map(&:strip)
    return parse_rational(parts[0]) if parts.length == 1

    return nil unless parts.length == 3
    deg = parse_rational(parts[0])
    min = parse_rational(parts[1])
    sec = parse_rational(parts[2])
    return nil unless deg && min && sec

    (deg + min / 60.0 + sec / 3600.0).round(7)
  rescue
    nil
  end

  # Parse "37/1" or "4.5" → Float
  def self.parse_rational(str)
    return nil if str.blank?
    s = str.to_s.strip
    if s.include?("/")
      num, den = s.split("/").map(&:to_f)
      den.zero? ? nil : num / den
    else
      Float(s) rescue nil
    end
  end
end
