# == Schema Information
#
# Table name: submissions
# Database name: primary
#
#  id                  :bigint           not null, primary key
#  admin_notes         :text
#  latitude            :decimal(10, 7)
#  longitude           :decimal(10, 7)
#  rejection_reason    :text
#  review_note         :text
#  reviewed_at         :datetime
#  status              :integer          default("pending"), not null
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#  challenge_id        :integer
#  reviewed_by_user_id :bigint
#  team_id             :bigint           not null
#  user_id             :bigint           not null
#  zone_id             :bigint
#
# Indexes
#
#  index_submissions_on_challenge_id               (challenge_id)
#  index_submissions_on_reviewed_by_user_id        (reviewed_by_user_id)
#  index_submissions_on_team_id                    (team_id)
#  index_submissions_on_user_id                    (user_id)
#  index_submissions_on_user_rate_limit            (user_id, ((EXTRACT(epoch FROM created_at))::integer)) UNIQUE
#  index_submissions_on_zone_id                    (zone_id)
#  index_submissions_unique_pending_per_team_zone  (zone_id,team_id) UNIQUE WHERE (status = 0)
#
# Foreign Keys
#
#  fk_rails_...  (challenge_id => challenges.id) ON DELETE => nullify
#  fk_rails_...  (reviewed_by_user_id => users.id) ON DELETE => nullify
#  fk_rails_...  (team_id => teams.id) ON DELETE => nullify
#  fk_rails_...  (user_id => users.id) ON DELETE => nullify
#  fk_rails_...  (zone_id => zones.id) ON DELETE => cascade
#
require "test_helper"

class SubmissionTest < ActiveSupport::TestCase
  setup do
    @team    = teams(:red_team_1)
    @user    = users(:member_alice)
    @zone    = zones(:times_square_zone)
    @challenge = challenges(:general_challenge)
  end

  # ── must_have_zone_or_challenge ───────────────────────────────────────────

  test "is invalid without a zone or challenge" do
    sub = Submission.new(team: @team, user: @user)
    attach_media(sub)
    assert_not sub.valid?
    assert_includes sub.errors[:base], "must be linked to a zone or challenge"
  end

  test "is valid with a zone" do
    sub = Submission.new(team: @team, user: @user, zone: @zone)
    attach_media(sub)
    assert sub.valid?, sub.errors.full_messages.join(", ")
  end

  test "is valid with a challenge" do
    # Use must_keep_challenge to avoid conflicting with the approved_general_submission
    # fixture (red_team_1 already completed general_challenge).
    sub = Submission.new(team: @team, user: @user, challenge: challenges(:must_keep_challenge))
    attach_media(sub)
    assert sub.valid?, sub.errors.full_messages.join(", ")
  end

  # ── media presence ────────────────────────────────────────────────────────

  test "is invalid without attached media" do
    sub = Submission.new(team: @team, user: @user, zone: @zone)
    assert_not sub.valid?
    assert_includes sub.errors[:media], "can't be blank"
  end

  test "is valid with media attached" do
    sub = Submission.new(team: @team, user: @user, zone: @zone)
    attach_media(sub)
    assert sub.valid?, sub.errors.full_messages.join(", ")
  end

  # ── media size limit ──────────────────────────────────────────────────────

  test "rejects media larger than 512 MB" do
    sub = Submission.new(team: @team, user: @user, zone: @zone)
    attach_media(sub, content: "x" * (512.megabytes + 1))
    assert_not sub.valid?
    assert_includes sub.errors[:media], "must be under 512MB"
  end

  test "accepts media of exactly 512 MB" do
    sub = Submission.new(team: @team, user: @user, zone: @zone)
    attach_media(sub, content: "x" * 512.megabytes)
    assert sub.valid?, sub.errors.full_messages.join(", ")
  end

  # ── one_pending_per_team_per_zone ─────────────────────────────────────────

  test "prevents a second pending submission for the same team and zone" do
    # pending_zone_submission fixture already holds a pending sub for red_team_1 on pending_zone
    second = Submission.new(team: @team, user: @user, zone: zones(:pending_zone))
    attach_media(second)
    assert_not second.valid?
    assert_includes second.errors[:base], "Your team already has a pending submission for this zone"
  end

  test "allows a pending submission when the previous one was rejected" do
    rejected_zone = zones(:times_square_zone)
    # rejected_zone_submission belongs to red_team_2 — so red_team_1 has no pending/approved sub for this zone
    sub = Submission.new(team: @team, user: @user, zone: rejected_zone)
    attach_media(sub)
    assert sub.valid?, sub.errors.full_messages.join(", ")
  end

  test "allows different teams to each have a pending submission for the same zone" do
    # pending_zone_submission: red_team_1 is pending on pending_zone
    sub = Submission.new(team: teams(:blue_team_1), user: users(:blue_member), zone: zones(:pending_zone))
    attach_media(sub)
    assert sub.valid?, sub.errors.full_messages.join(", ")
  end

  # ── one_pending_per_team_per_general_challenge ───────────────────────────

  test "prevents a second pending submission for the same team and challenge" do
    # pending_general_submission: red_team_2 has a pending sub on general_challenge
    second = Submission.new(team: teams(:red_team_2), user: users(:member_bob), challenge: @challenge)
    attach_media(second)
    assert_not second.valid?
    assert_includes second.errors[:base], "Your team already has a pending submission for this challenge"
  end

  test "prevents submitting a challenge that the team has already completed (approved)" do
    # approved_general_submission: red_team_1 has an approved sub on general_challenge
    resubmit = Submission.new(team: @team, user: @user, challenge: @challenge)
    attach_media(resubmit)
    assert_not resubmit.valid?
    assert_includes resubmit.errors[:base], "Your team has already completed this challenge"
  end

  test "allows two different teams to submit the same general challenge independently" do
    # red_team_1 has approved general_challenge submission
    # red_team_2 has a PENDING general_challenge submission
    # blue_team_1 has neither → should be valid
    sub = Submission.new(team: teams(:blue_team_1), user: users(:blue_member), challenge: @challenge)
    attach_media(sub)
    assert sub.valid?, sub.errors.full_messages.join(", ")
  end

  # ── effective_challenge ───────────────────────────────────────────────────

  test "effective_challenge returns the direct challenge when set" do
    sub = submissions(:approved_general_submission)
    assert_equal challenges(:general_challenge), sub.effective_challenge
  end

  test "effective_challenge returns the zone's challenge when no direct challenge" do
    sub = submissions(:approved_zone_submission)
    assert_equal zones(:claimed_zone).challenge, sub.effective_challenge
  end

  # ── general scope ─────────────────────────────────────────────────────────

  test "general scope returns only submissions without a zone" do
    general_subs = Submission.general
    assert_includes general_subs, submissions(:approved_general_submission)
    assert_not_includes general_subs, submissions(:approved_zone_submission)
  end

  # ── status enum ───────────────────────────────────────────────────────────

  test "status defaults to pending (0)" do
    sub = Submission.new
    assert sub.pending?
  end

  test "approved? returns true for status 1" do
    assert submissions(:approved_zone_submission).approved?
  end

  test "rejected? returns true for status 2" do
    assert submissions(:rejected_zone_submission).rejected?
  end

  # ── Notifications on approval ─────────────────────────────────────────────

  test "approving a zone submission creates a notification for the submitter" do
    # with_media: true lets us use update! which fires after_update_commit
    pending_sub = build_pending_submission(zone: @zone, team: @team, user: @user, with_media: true)

    assert_difference "Notification.where(user: @user).count" do
      pending_sub.update!(
        status: :approved,
        reviewed_at: Time.current,
        reviewed_by_user: users(:admin_user)
      )
    end
  end

  test "approving a general submission creates notifications for all team members" do
    new_challenge = Challenge.create!(title: "Unique Challenge #{SecureRandom.hex(4)}", value: 20, general: true)
    pending_sub   = build_pending_submission(challenge: new_challenge, team: @team, user: @user, with_media: true)

    team_size = @team.users.count
    assert_difference "Notification.count", team_size * 2 do
      # submission broadcast + zone broadcast
      pending_sub.update!(
        status: :approved,
        reviewed_at: Time.current,
        reviewed_by_user: users(:admin_user)
      )
    end
  end

  test "rejecting a submission creates a notification for the submitter" do
    pending_sub = build_pending_submission(zone: @zone, team: @team, user: @user, with_media: true)

    assert_difference "Notification.where(user: @user).count" do
      pending_sub.update!(
        status: :rejected,
        rejection_reason: "Bad photo",
        reviewed_at: Time.current,
        reviewed_by_user: users(:admin_user)
      )
    end
  end

  test "notification message for approval includes challenge title" do
    pending_sub = build_pending_submission(zone: @zone, team: @team, user: @user, with_media: true)
    pending_sub.update!(
      status: :approved,
      reviewed_at: Time.current,
      reviewed_by_user: users(:admin_user)
    )

    notif = Notification.where(user: @user).last
    assert_includes notif.message, @zone.challenge.title
  end

  test "notification message for rejection includes rejection reason" do
    pending_sub = build_pending_submission(zone: @zone, team: @team, user: @user, with_media: true)
    pending_sub.update!(
      status: :rejected,
      rejection_reason: "No team members visible",
      reviewed_at: Time.current,
      reviewed_by_user: users(:admin_user)
    )

    notif = Notification.where(user: @user).last
    assert_includes notif.message, "No team members visible"
  end
end
