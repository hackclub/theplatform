class ExtractExifJob < ApplicationJob
  queue_as :default

  def perform(blob_id)
    blob = ActiveStorage::Blob.find_by(id: blob_id)
    return unless blob
    return if blob.metadata.key?("exif")

    result = ExifService.extract(blob)
    exif_patch = { "exif" => result.transform_keys(&:to_s) }.to_json

    # Merge at the DB level so concurrent metadata writers (e.g. ActiveStorage
    # analysis writing width/height) can't clobber each other via stale reads.
    ActiveStorage::Blob
      .where(id: blob.id)
      .update_all([ "metadata = (COALESCE(metadata, '{}')::jsonb || ?::jsonb)::text", exif_patch ])
  end
end
