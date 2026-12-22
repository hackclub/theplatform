# == Schema Information
#
# Table name: users
# Database name: primary
#
#  id                    :bigint           not null, primary key
#  avatar_url            :string
#  bypass_location_modal :boolean          default(FALSE), not null
#  email                 :string
#  game_authorized_at    :datetime
#  hca_access_token      :text
#  last_synced_at        :datetime
#  name                  :string
#  phone_number          :string
#  preferred_name        :string
#  role                  :string           default("member"), not null
#  slack_synced_at       :datetime
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  airtable_id           :string
#  hca_id                :string
#  slack_id              :string
#  team_id               :bigint
#
# Indexes
#
#  index_users_on_airtable_id  (airtable_id) UNIQUE
#  index_users_on_hca_id       (hca_id) UNIQUE
#  index_users_on_team_id      (team_id)
#
# Foreign Keys
#
#  fk_rails_...  (team_id => teams.id)
#
require "test_helper"

class UserTest < ActiveSupport::TestCase
  # ── display_name ─────────────────────────────────────────────────────────

  test "display_name returns preferred_name when set" do
    user = users(:preferred_name_member)
    assert_equal "Frankie", user.display_name
  end

  test "display_name falls back to name when no preferred_name" do
    user = users(:member_alice)
    assert_equal "Alice Smith", user.display_name
  end

  test "display_name returns 'Player' when both name and preferred_name are blank" do
    user = User.new
    assert_equal "Player", user.display_name
  end

  # ── display_initial ───────────────────────────────────────────────────────

  test "display_initial returns upcased first char of display_name" do
    user = users(:member_alice)
    assert_equal "A", user.display_initial
  end

  test "display_initial returns 'P' for user with no name (falls back to 'Player')" do
    user = User.new
    # display_name returns "Player" when name and preferred_name are blank
    assert_equal "P", user.display_initial
  end

  test "display_initial uses preferred_name over name" do
    user = users(:preferred_name_member)
    assert_equal "F", user.display_initial
  end

  # ── admin? ────────────────────────────────────────────────────────────────

  test "admin? returns true for admin role" do
    assert users(:admin_user).admin?
  end

  test "admin? returns false for member role" do
    assert_not users(:member_alice).admin?
  end

  test "admin? returns true for whitelisted email" do
    user = User.new(email: "staff@hackclub.com", hca_id: "hca_staff_test")
    assert user.admin?
  end

  # ── game_authorized? ──────────────────────────────────────────────────────

  test "game_authorized? returns true when game_authorized_at is set" do
    assert users(:member_alice).game_authorized?
  end

  test "game_authorized? returns false when game_authorized_at is nil" do
    user = users(:blue_member_2)
    assert_not user.game_authorized?
  end

  test "game_authorized? returns true when email is in allowed_emails whitelist" do
    user = User.new(email: "staff@hackclub.com", hca_id: "hca_staff_test")
    assert user.game_authorized?
  end

  test "game_authorized? returns false when email is not whitelisted and game_authorized_at is nil" do
    user = User.new(email: "notwhitelisted@example.com", hca_id: "hca_notlisted")
    assert_not user.game_authorized?
  end

  # ── Validations ───────────────────────────────────────────────────────────

  test "hca_id must be unique" do
    original = users(:member_alice)
    duplicate = User.new(
      name: "Duplicate",
      email: "dup@example.com",
      hca_id: original.hca_id
    )
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:hca_id], "has already been taken"
  end

  test "hca_id allows multiple nil values" do
    user1 = User.create!(name: "No HCA 1", email: "nohca1@example.com", hca_id: nil)
    user2 = User.new(name: "No HCA 2", email: "nohca2@example.com", hca_id: nil)
    assert user2.valid?
  end

  # ── Scopes ────────────────────────────────────────────────────────────────

  test "admins scope returns only admin-role users" do
    admins = User.admins
    assert_includes admins, users(:admin_user)
    assert_not_includes admins, users(:member_alice)
  end

  # ── find_or_create_from_omniauth ─────────────────────────────────────────

  test "find_or_create_from_omniauth creates a new user from auth hash" do
    auth = OmniAuth::AuthHash.new(
      uid: "new_hca_999",
      info: OmniAuth::AuthHash.new(email: "newplayer@hackclub.com", name: "New Player", slack_id: nil),
      credentials: OmniAuth::AuthHash.new(token: "token_abc")
    )
    assert_difference "User.count", 1 do
      user = User.find_or_create_from_omniauth(auth)
      assert_equal "new_hca_999", user.hca_id
      assert_equal "newplayer@hackclub.com", user.email
      assert_equal "New Player", user.name
    end
  end

  test "find_or_create_from_omniauth finds existing user by hca_id" do
    existing = users(:member_alice)
    auth = OmniAuth::AuthHash.new(
      uid: existing.hca_id,
      info: OmniAuth::AuthHash.new(email: "alice@hackclub.com", name: "Alice Smith", slack_id: nil),
      credentials: OmniAuth::AuthHash.new(token: "new_token")
    )
    assert_no_difference "User.count" do
      user = User.find_or_create_from_omniauth(auth)
      assert_equal existing.id, user.id
    end
  end

  test "find_or_create_from_omniauth finds existing user by email when hca_id not yet set" do
    existing = users(:unassigned_member)
    existing.update_column(:hca_id, nil)

    auth = OmniAuth::AuthHash.new(
      uid: "fresh_hca_id",
      info: OmniAuth::AuthHash.new(email: existing.email, name: existing.name, slack_id: nil),
      credentials: OmniAuth::AuthHash.new(token: "some_token")
    )
    assert_no_difference "User.count" do
      user = User.find_or_create_from_omniauth(auth)
      assert_equal existing.id, user.id
      assert_equal "fresh_hca_id", user.hca_id
    end
  end

  test "find_or_create_from_omniauth raises when hca_id is blank" do
    auth = OmniAuth::AuthHash.new(
      uid: "",
      info: OmniAuth::AuthHash.new(email: "x@x.com", name: "X", slack_id: nil),
      credentials: OmniAuth::AuthHash.new(token: "t")
    )
    err = assert_raises(RuntimeError) { User.find_or_create_from_omniauth(auth) }
    assert_match(/Missing HCA user ID/, err.message)
  end

  # ── Associations ─────────────────────────────────────────────────────────

  test "user belongs to a team" do
    assert_equal teams(:red_team_1), users(:member_alice).team
  end

  test "user without a team has nil team" do
    assert_nil users(:unassigned_member).team
  end

  test "house is derived from team" do
    assert_equal houses(:red_house), users(:member_alice).house
  end

  test "house is nil for user with no team" do
    assert_nil users(:unassigned_member).house
  end
end
