class ExtractExifJob < ApplicationJob
  queue_as :default

  def perform(blob_id)
    blob = ActiveStorage::Blob.find_by(id: blob_id)
    return unless blob
    return if blob.metadata.key?("exif")

    result = ExifService.extract(blob)

    blob.with_lock do
      next if blob.metadata.key?("exif")
      blob.update_column(:metadata, blob.metadata.merge("exif" => result.transform_keys(&:to_s)).to_json)
    end
  end
end
