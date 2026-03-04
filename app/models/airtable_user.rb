class AirtableUser < AirpplicationRecord
  self.table_name = "Users"

  field :name, "name"
  field :email, "email"
  field :team, "team"
  field :number, "number"
  field :role, "role"

  validates :first_name, :email, presence: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }

  before_save :normalize_email

  private

  def normalize_email
    self.email = email&.downcase&.strip
  end
end
