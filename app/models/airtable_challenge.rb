class AirtableChallenge < AirpplicationRecord
  self.table_name = "Challenges"

  field :title, "title"
  field :description, "description"
  field :points, "points"
  field :status, "status"              # Single Select: "Unclaimed" / "Pending" / "Claimed"
  field :completed_by, "completed_by"  # linked record → array of rec IDs
  field :zone_coordinates, "zone_coordinates"
  field :db_id, "db_id"
  field :last_synced_at, "last_synced_at"
  field :last_modified_time, "Last Modified Time", readonly: true

  validates :title, presence: true, if: :new_record?
end
