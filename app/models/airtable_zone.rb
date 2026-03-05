class AirtableZone < AirpplicationRecord
  self.table_name = "Zones"

  field :name, "name"
  field :external_id, "external_id"
  field :coordinates, "coordinates"       # JSON string
  field :status, "status"                 # Single Select: "Unclaimed" / "Pending" / "Claimed"
  field :challenge, "challenge"           # linked record → array of rec IDs
  field :db_id, "db_id"
  field :last_synced_at, "last_synced_at"
  field :last_modified_time, "Last Modified Time", readonly: true

  validates :external_id, presence: true
end
