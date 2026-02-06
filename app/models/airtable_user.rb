class AirtableUser < AirpplicationRecord
  self.table_name = "Users"

  field :name, "name"
  field :email, "email"

  validates :first_name, :email, presence: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }

  before_save :normalize_email
  after_create :send_welcome_email

  private

  def normalize_email
    self.email = email&.downcase&.strip
  end

  def send_welcome_email
    # ...
  end
end
