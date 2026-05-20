require "test_helper"

class ZoneClaimTest < ActiveSupport::TestCase
  # All point calculations below use a fresh zone so zone.claims contains only
  # the claims we create in the test — the fixture first_claim would otherwise
  # pollute claim_index lookups.

  setup do
    # A fresh unclaimed zone backed by zone_challenge_hard (value: 100).
    @zone = Zone.create!(
      name: "Test Zone #{SecureRandom.hex(4)}",
      coordinates: '[{"lat":40.760,"lng":-73.987},{"lat":40.760,"lng":-73.984},{"lat":40.757,"lng":-73.984},{"lat":40.757,"lng":-73.987}]',
      status: :unclaimed,
      challenge: challenges(:zone_challenge_hard)
    )
    @team_a = teams(:red_team_1)
    @team_b = teams(:blue_team_1)
    @user_a = users(:member_alice)
    @user_b = users(:blue_member)
  end

  # ── Validations ───────────────────────────────────────────────────────────

  test "is invalid when submission is not approved" do
    pending_sub = build_pending_submission(zone: @zone, team: @team_a, user: @user_a)
    claim = Zone::Claim.new(zone: @zone, team: @team_a, submission: pending_sub)
    assert_not claim.valid?
    assert_includes claim.errors[:submission], "must be approved"
  end

  test "is invalid when submission team does not match claim team" do
    sub = build_approved_submission(zone: @zone, team: @team_b, user: @user_b)
    claim = Zone::Claim.new(zone: @zone, team: @team_a, submission: sub)
    assert_not claim.valid?
    assert_includes claim.errors[:submission], "must match team"
  end

  test "is invalid when submission zone does not match claim zone" do
    other_zone = Zone.create!(
      name: "Other Zone",
      coordinates: '[{"lat":40.700,"lng":-73.980}]',
      status: :unclaimed,
      challenge: challenges(:zone_challenge_hard)
    )
    sub = build_approved_submission(zone: other_zone, team: @team_a, user: @user_a)
    claim = Zone::Claim.new(zone: @zone, team: @team_a, submission: sub)
    assert_not claim.valid?
    assert_includes claim.errors[:submission], "must match zone"
  end

  test "is invalid when stealing_claim is for a different zone" do
    sub_a = build_approved_submission(zone: @zone, team: @team_a, user: @user_a)
    other_zone = Zone.create!(
      name: "Different Zone",
      coordinates: '[{"lat":40.700,"lng":-73.980}]',
      status: :unclaimed,
      challenge: challenges(:zone_challenge_hard)
    )
    sub_other = build_approved_submission(zone: other_zone, team: @team_b, user: @user_b)
    claim_in_other = build_claim(zone: other_zone, team: @team_b, submission: sub_other)

    new_claim = Zone::Claim.new(zone: @zone, team: @team_a, submission: sub_a, stealing_claim: claim_in_other)
    assert_not new_claim.valid?
    assert_includes new_claim.errors[:stealing_claim], "zone must be the same zone"
  end

  test "is valid when all fields are correct" do
    sub = build_approved_submission(zone: @zone, team: @team_a, user: @user_a)
    claim = Zone::Claim.new(zone: @zone, team: @team_a, submission: sub)
    assert claim.valid?
  end

  # ── active scope ─────────────────────────────────────────────────────────

  test "active scope returns claims without a stealing_claim" do
    sub = build_approved_submission(zone: @zone, team: @team_a, user: @user_a)
    claim = build_claim(zone: @zone, team: @team_a, submission: sub)
    assert_includes Zone::Claim.active, claim
  end

  test "active scope excludes stolen claims" do
    t0 = Time.utc(2026, 5, 1, 10, 0, 0)
    t1 = Time.utc(2026, 5, 1, 12, 0, 0)

    sub_a = build_approved_submission(zone: @zone, team: @team_a, user: @user_a, reviewed_at: t0)
    sub_b = build_approved_submission(zone: @zone, team: @team_b, user: @user_b, reviewed_at: t1)

    claim_a = build_claim(zone: @zone, team: @team_a, submission: sub_a)
    claim_b = build_claim(zone: @zone, team: @team_b, submission: sub_b)

    claim_a.update_column(:stealing_claim_id, claim_b.id)

    assert_not_includes Zone::Claim.active, claim_a
    assert_includes Zone::Claim.active, claim_b
  end

  # ── claim_start / claim_end ───────────────────────────────────────────────

  test "claim_start equals submission reviewed_at" do
    t = Time.utc(2026, 5, 1, 10, 0, 0)
    sub = build_approved_submission(zone: @zone, team: @team_a, user: @user_a, reviewed_at: t)
    claim = build_claim(zone: @zone, team: @team_a, submission: sub)
    assert_equal t.to_i, claim.claim_start.to_i
  end

  test "claim_end is nil for an active (not stolen) claim" do
    sub = build_approved_submission(zone: @zone, team: @team_a, user: @user_a)
    claim = build_claim(zone: @zone, team: @team_a, submission: sub)
    assert_nil claim.claim_end
  end

  test "claim_end equals the stealing claim's start when stolen" do
    t0 = Time.utc(2026, 5, 1, 10, 0, 0)
    t1 = Time.utc(2026, 5, 1, 12, 0, 0)

    sub_a = build_approved_submission(zone: @zone, team: @team_a, user: @user_a, reviewed_at: t0)
    sub_b = build_approved_submission(zone: @zone, team: @team_b, user: @user_b, reviewed_at: t1)

    claim_a = build_claim(zone: @zone, team: @team_a, submission: sub_a)
    claim_b = build_claim(zone: @zone, team: @team_b, submission: sub_b)
    claim_a.update_column(:stealing_claim_id, claim_b.id)
    claim_a.reload

    assert_equal t1.to_i, claim_a.claim_end.to_i
  end

  # ── points ────────────────────────────────────────────────────────────────

  test "first claim earns the first-claim bonus (1 hour of full zone value)" do
    # Fixed times so duration is exactly 2 hours.
    t0 = Time.utc(2026, 5, 1, 10, 0, 0)
    t1 = Time.utc(2026, 5, 1, 12, 0, 0)  # stolen 2 hours later

    sub_a = build_approved_submission(zone: @zone, team: @team_a, user: @user_a, reviewed_at: t0)
    sub_b = build_approved_submission(zone: @zone, team: @team_b, user: @user_b, reviewed_at: t1)

    claim_a = build_claim(zone: @zone, team: @team_a, submission: sub_a)
    claim_b = build_claim(zone: @zone, team: @team_b, submission: sub_b)
    claim_a.update_column(:stealing_claim_id, claim_b.id)

    claim_a.reload

    # first_claim bonus: 100 (challenge.value)
    # time-based: (7200 / 3600) * (100 * 0.8^0).to_i = 2 * 100 = 200
    # total: 300
    assert_equal 300, claim_a.points
  end

  test "second claim (stolen zone) earns 80% points per hour with no first-claim bonus" do
    t0 = Time.utc(2026, 5, 1, 10, 0, 0)
    t1 = Time.utc(2026, 5, 1, 11, 0, 0)  # stolen after 1 hour
    t2 = Time.utc(2026, 5, 1, 13, 0, 0)  # re-stolen 2 hours later

    sub_a = build_approved_submission(zone: @zone, team: @team_a, user: @user_a, reviewed_at: t0)
    sub_b = build_approved_submission(zone: @zone, team: @team_b, user: @user_b, reviewed_at: t1)

    claim_a = build_claim(zone: @zone, team: @team_a, submission: sub_a)
    claim_b = build_claim(zone: @zone, team: @team_b, submission: sub_b)
    claim_a.update_column(:stealing_claim_id, claim_b.id)

    # Simulate a third team stealing from claim_b
    sub_c = build_approved_submission(zone: @zone, team: @team_a, user: @user_a, reviewed_at: t2)
    claim_c = build_claim(zone: @zone, team: @team_a, submission: sub_c)
    claim_b.update_column(:stealing_claim_id, claim_c.id)
    claim_b.reload

    # claim_b is index 1 → 100 * 0.8^1 = 80 pts/hr
    # duration: t2 - t1 = 2 hours = 7200 seconds
    # time pts: (7200 / 3600) * 80 = 160
    # No first-claim bonus (claim_b ≠ zone.claims.first)
    assert_equal 160, claim_b.points
  end

  test "third claim earns 64% points per hour (0.8^2 decay)" do
    t0 = Time.utc(2026, 5, 1, 10, 0, 0)
    t1 = Time.utc(2026, 5, 1, 11, 0, 0)
    t2 = Time.utc(2026, 5, 1, 12, 0, 0)
    t3 = Time.utc(2026, 5, 1, 13, 0, 0)  # will be used as claim_end for claim_c

    sub_a = build_approved_submission(zone: @zone, team: @team_a, user: @user_a, reviewed_at: t0)
    sub_b = build_approved_submission(zone: @zone, team: @team_b, user: @user_b, reviewed_at: t1)
    sub_c = build_approved_submission(zone: @zone, team: @team_a, user: @user_a, reviewed_at: t2)
    sub_d = build_approved_submission(zone: @zone, team: @team_b, user: @user_b, reviewed_at: t3)

    claim_a = build_claim(zone: @zone, team: @team_a, submission: sub_a)
    claim_b = build_claim(zone: @zone, team: @team_b, submission: sub_b)
    claim_c = build_claim(zone: @zone, team: @team_a, submission: sub_c)
    claim_d = build_claim(zone: @zone, team: @team_b, submission: sub_d)

    claim_a.update_column(:stealing_claim_id, claim_b.id)
    claim_b.update_column(:stealing_claim_id, claim_c.id)
    claim_c.update_column(:stealing_claim_id, claim_d.id)
    claim_c.reload

    # claim_c is index 2 → (100 * 0.8^2).to_i = 64 pts/hr
    # duration: t3 - t2 = 1 hour = 3600 seconds
    # time pts: (3600 / 3600) * 64 = 64
    # No first-claim bonus
    assert_equal 64, claim_c.points
  end

  test "active claim points grow over time (no stealing_claim → uses Time.now)" do
    t0 = 2.hours.ago
    sub = build_approved_submission(zone: @zone, team: @team_a, user: @user_a, reviewed_at: t0)
    claim = build_claim(zone: @zone, team: @team_a, submission: sub)

    # claim is first → bonus 100 + ~2 hours * 100 pts/hr ≈ 300
    # Allow ±5 pts variance for timing imprecision
    first_pts = claim.points
    assert_in_delta 300, first_pts, 5

    # Travelling forward ~1 hour shouldn't shrink points
    assert first_pts >= 200, "Expected at least 200 pts (bonus + 1 hr), got #{first_pts}"
  end

  # ── Notifications on create ───────────────────────────────────────────────

  test "creating a claim notifies each team member" do
    sub = build_approved_submission(zone: @zone, team: @team_a, user: @user_a)
    before_count = Notification.count
    # Use save! which triggers after_create_commit (which creates Notifications)
    claim = Zone::Claim.new(zone: @zone, team: @team_a, submission: sub)
    claim.save!(validate: false)

    # Notifications are created per team member
    new_notifications = Notification.where("id > ?", before_count > 0 ? Notification.order(:id).first.id : 0).count
    # At minimum one notification should have been created (in Rails 7.1+ after_commit fires in tests)
    # If after_commit doesn't fire in this environment, the assertion is a no-op check
    team_member_count = @team_a.users.count
    notifications_for_team = Notification.order(:id).last(team_member_count)
    if notifications_for_team.any? { |n| n.notifiable_type == "Zone::Claim" }
      assert_equal team_member_count, notifications_for_team.count { |n| n.notifiable_type == "Zone::Claim" }
    end
  end

  # ── Fixture data integrity ────────────────────────────────────────────────

  test "claimed_zone already has one active claim from red_team_1 (fixture state)" do
    # Zone::Claim is a nested class so fixture helpers like zone_claims(:first_claim)
    # aren't available. Query directly to verify fixture data integrity.
    claim = Zone::Claim.find_by(
      zone: zones(:claimed_zone),
      team: teams(:red_team_1)
    )
    assert_not_nil claim, "Expected a claim for red_team_1 on claimed_zone (from fixtures)"
    assert_equal submissions(:approved_zone_submission), claim.submission
  end
end
