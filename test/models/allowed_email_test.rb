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
require "test_helper"

class AllowedEmailTest < ActiveSupport::TestCase
  test "allows? returns true for a whitelisted email" do
    assert AllowedEmail.allows?("staff@hackclub.com")
  end

  test "allows? is case-insensitive" do
    assert AllowedEmail.allows?("STAFF@hackclub.com")
    assert AllowedEmail.allows?("Staff@Hackclub.Com")
  end

  test "allows? returns false for an unknown email" do
    assert_not AllowedEmail.allows?("nobody@example.com")
  end

  test "email must be unique" do
    AllowedEmail.create!(email: "unique@example.com")
    duplicate = AllowedEmail.new(email: "unique@example.com")
    assert_not duplicate.valid?
  end

  test "email is normalized to lowercase on save" do
    ae = AllowedEmail.create!(email: "Upper@Example.COM")
    assert_equal "upper@example.com", ae.email
  end
end
