# frozen_string_literal: true

# == Schema Information
#
# Table name: allowed_emails
# Database name: primary
#
#  id         :bigint           not null, primary key
#  email      :string           not null
#  note       :string
#  created_at :datetime         not null
#  updated_at :datetime         not null
#
# Indexes
#
#  index_allowed_emails_on_email  (email) UNIQUE
#
class AllowedEmail < ApplicationRecord
  validates :email, presence: true, uniqueness: { case_sensitive: false }, format: { with: URI::MailTo::EMAIL_REGEXP }

  before_save { self.email = email.downcase.strip }

  def self.allows?(email)
    where("lower(email) = ?", email.to_s.downcase.strip).exists?
  end
end
