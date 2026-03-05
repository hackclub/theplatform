class AirtableHouse < AirpplicationRecord
  self.table_name = "Houses"

  field :name, "name"
  field :db_id, "db_id"
  field :last_synced_at, "last_synced_at"
  field :last_modified_time, "Last Modified Time", readonly: true

  validates :name, presence: true, if: :new_record?
end
