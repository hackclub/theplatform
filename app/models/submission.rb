class Submission < ApplicationRecord
  belongs_to :zone,              optional: true
  belongs_to :challenge,         optional: true
  belongs_to :user
  belongs_to :team
  belongs_to :reviewed_by_user,  class_name: "User", optional: true

  has_one_attached :media

  enum :status, { pending: 0, approved: 1, rejected: 2 }

  validates :media, presence: true
  validate  :media_size_within_limit
  validate  :must_have_zone_or_challenge
  validate  :one_pending_per_team_per_target, on: :create

  def effective_challenge
    challenge || zone&.challenge
  end

  private

  def media_size_within_limit
    return unless media.attached?
    errors.add(:media, "must be under 25MB") if media.blob.byte_size > 25.megabytes
  end

  def must_have_zone_or_challenge
    errors.add(:base, "must be linked to a zone or challenge") if zone_id.blank? && challenge_id.blank?
  end

  def one_pending_per_team_per_target
    if zone_id.present?
      if Submission.pending.where(zone_id: zone_id, team_id: team_id).exists?
        errors.add(:base, "Your team already has a pending submission for this zone")
      end
    elsif challenge_id.present?
      if Submission.approved.where(challenge_id: challenge_id, team_id: team_id).exists?
        errors.add(:base, "Your team has already completed this challenge")
      end
      if Submission.pending.where(challenge_id: challenge_id, team_id: team_id).exists?
        errors.add(:base, "Your team already has a pending submission for this challenge")
      end
    end
  end
end
