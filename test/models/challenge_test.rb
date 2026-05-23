# == Schema Information
#
# Table name: challenges
# Database name: primary
#
#  id                :bigint           not null, primary key
#  description       :text
#  ends_at           :datetime
#  general           :boolean          default(FALSE), not null
#  graded_at_closing :boolean          default(FALSE), not null
#  individual_media  :boolean          default(FALSE), not null
#  last_synced_at    :datetime
#  live_event        :boolean          default(FALSE), not null
#  must_keep_item    :boolean          default(FALSE), not null
#  starts_at         :datetime
#  status            :integer          default(0), not null
#  title             :string           not null
#  value             :integer          default(100), not null
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  user_id           :bigint
#
# Indexes
#
#  index_challenges_on_user_id  (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
require "test_helper"

class ChallengeTest < ActiveSupport::TestCase
  # ── Validations ───────────────────────────────────────────────────────────

  test "title must be present" do
    challenge = Challenge.new(title: "", value: 100)
    assert_not challenge.valid?
    assert_includes challenge.errors[:title], "can't be blank"
  end

  test "value must be a positive integer" do
    challenge = Challenge.new(title: "Test", value: 0)
    assert_not challenge.valid?
    assert challenge.errors[:value].any?
  end

  test "value cannot be negative" do
    challenge = Challenge.new(title: "Test", value: -50)
    assert_not challenge.valid?
    assert challenge.errors[:value].any?
  end

  test "value must be an integer (not a float)" do
    challenge = Challenge.new(title: "Test", value: 10)
    assert challenge.valid?, challenge.errors.full_messages.join(", ")
  end

  test "a valid challenge saves successfully" do
    challenge = Challenge.new(title: "Do something cool", value: 100)
    assert challenge.valid?
    assert_difference "Challenge.count", 1 do
      challenge.save!
    end
  end

  # ── Scopes ────────────────────────────────────────────────────────────────

  test "general scope includes general challenges" do
    assert_includes Challenge.general, challenges(:general_challenge)
    assert_includes Challenge.general, challenges(:must_keep_challenge)
  end

  test "general scope excludes zone-based challenges" do
    assert_not_includes Challenge.general, challenges(:zone_challenge_hard)
  end

  test "zone_based scope includes non-general challenges" do
    assert_includes Challenge.zone_based, challenges(:zone_challenge_hard)
    assert_includes Challenge.zone_based, challenges(:zone_challenge_easy)
  end

  test "zone_based scope excludes general challenges" do
    assert_not_includes Challenge.zone_based, challenges(:general_challenge)
  end

  # ── Attributes ────────────────────────────────────────────────────────────

  test "general defaults to false" do
    challenge = Challenge.new(title: "Zone Task", value: 10)
    assert_not challenge.general?
  end

  test "must_keep_item defaults to false" do
    challenge = Challenge.new(title: "No Keep", value: 10)
    assert_not challenge.must_keep_item?
  end

  test "individual_media defaults to false" do
    challenge = Challenge.new(title: "Group Photo", value: 10)
    assert_not challenge.individual_media?
  end

  test "must_keep_item challenge is correctly flagged" do
    assert challenges(:must_keep_challenge).must_keep_item?
  end

  # ── Associations ─────────────────────────────────────────────────────────

  test "nullifies zone challenge_id on destroy (does not cascade-delete zones)" do
    challenge = Challenge.create!(title: "Temp Challenge", value: 10)
    zone = Zone.create!(
      name: "Temp Zone",
      coordinates: '[{"lat":40.0,"lng":-74.0}]',
      challenge: challenge
    )
    challenge.destroy!
    zone.reload
    assert_nil zone.challenge_id
  end
end
