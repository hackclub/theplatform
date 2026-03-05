class AirtableTeam < AirpplicationRecord
  self.table_name = "Teams"

  field :number, "number"
  field :house, "house"   # linked record → array of rec IDs
  field :db_id, "db_id"
  field :last_synced_at, "last_synced_at"
  field :last_modified_time, "Last Modified Time", readonly: true

  validates :number, presence: true, if: :new_record?
end
