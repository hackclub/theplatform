class AirtableUser < AirpplicationRecord
  self.table_name = "Users"

  field :name, "name"
  field :email, "email"
  field :team, "team"   # linked record → array of rec IDs
  field :number, "number"
  field :role, "role"
  field :db_id, "db_id"
  field :last_synced_at, "last_synced_at"
  field :last_modified_time, "Last Modified Time", readonly: true

  validates :name, :email, presence: true, if: :new_record?
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }

  before_save :normalize_email

  private

  def normalize_email
    self.email = email&.downcase&.strip
  end
end
