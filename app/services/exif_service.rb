require "exifr/jpeg"
require "exifr/tiff"

class ExifService
  def self.extract(blob)
    blob.open do |tempfile|
      case blob.content_type
      when "image/jpeg", "image/jpg"
        exif = EXIFR::JPEG.new(tempfile.path)
      when "image/tiff"
        exif = EXIFR::TIFF.new(tempfile.path)
      else
        return { error: "EXIF not supported for #{blob.content_type}" }
      end

      return { error: "No EXIF data found" } unless exif.exif?

      {
        make:             exif.make,
        model:            exif.model,
        date_time:        exif.date_time&.to_s,
        width:            exif.width,
        height:           exif.height,
        gps_latitude:     exif.gps&.latitude,
        gps_longitude:    exif.gps&.longitude,
        exposure_time:    exif.exposure_time&.to_s,
        f_number:         exif.f_number&.to_f,
        iso:              exif.iso_speed_ratings,
        focal_length:     exif.focal_length&.to_s,
        flash:            exif.flash,
        software:         exif.software,
        orientation:      exif.orientation&.to_i
      }.compact
    end
  rescue => e
    { error: e.message }
  end
end
