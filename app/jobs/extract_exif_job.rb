class ExtractExifJob < ApplicationJob
  queue_as :default

  def perform(blob_id)
    blob = ActiveStorage::Blob.find_by(id: blob_id)
    return unless blob
    return if blob.metadata.key?("exif")

    result = ExifService.extract(blob)
    blob.update!(metadata: blob.metadata.merge("exif" => result.transform_keys(&:to_s)))
  end
end
