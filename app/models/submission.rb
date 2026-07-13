# == Schema Information
#
# Table name: submissions
# Database name: primary
#
#  id                  :bigint           not null, primary key
#  admin_notes         :text
#  latitude            :decimal(10, 7)
#  longitude           :decimal(10, 7)
#  public              :boolean          default(FALSE), not null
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
class Submission < ApplicationRecord
  belongs_to :zone,              optional: true
  belongs_to :challenge,         optional: true
  belongs_to :user
  belongs_to :team
  belongs_to :reviewed_by_user,  class_name: "User", optional: true
  has_one :claim, class_name: "Zone::Claim"

  has_one_attached :media

  enum :status, { pending: 0, approved: 1, rejected: 2 }

  validates :media, presence: true
  validate  :media_size_within_limit
  validate  :must_have_zone_or_challenge
  validate  :one_pending_per_team_per_target, on: :create

  scope :general, -> { where(zone_id: nil) }
  scope :public_submissions, -> { where(public: true) }

  after_create_commit -> { ExtractExifJob.perform_later(media.blob.id) if media.attached? }
  after_create_commit :deduplicate_rapid_submissions

  after_update_commit if: -> { status_previously_changed?(to: :approved) } do
    message = "Your team's submission for \"#{effective_challenge.title}\" was approved!"
    message += "\n>#{review_note}" if review_note.present?

    team.users.each do |user|
      Notification.create!(user:, notifiable: self, message:, link: Rails.application.routes.url_helpers.root_url)
    end

    if zone_id.nil?
      ch = effective_challenge
      points_msg = if ch&.live_event?
        "Your team's submission for the live event \"#{ch.title}\" was accepted! Points will be awarded by the event organisers."
      elsif ch&.graded_at_closing?
        "Your team has been awarded #{ch.value} base points for completing \"#{ch.title}\" — final points will be determined at the closing ceremony!"
      else
        "Your team has been awarded #{ch.value} points for completing \"#{ch.title}\"#{"\n#{review_note}" if review_note.present?}!"
      end
      team.users.each do |user|
        Notification.create!(user:, notifiable: self, message: points_msg)
      end
    end
  end

  after_update_commit if: -> { status_previously_changed?(to: :rejected) } do
    team.users.each do |user|
      Notification.create!(user:, notifiable: self, message: "Your team's submission for \"#{effective_challenge.title}\" was rejected: \n>#{rejection_reason}#{"\n#{review_note}" if review_note.present?}", link: Rails.application.routes.url_helpers.root_url)
    end
  end

  def effective_challenge
    challenge || zone&.challenge
  end

  private

  def deduplicate_rapid_submissions
    window = created_at..(created_at + 1.second)
    Submission.pending.where(user_id: user_id, created_at: window).order(:id).offset(1).delete_all
  end

  def media_size_within_limit
    return unless media.attached?
    errors.add(:media, "must be under 512MB") if media.blob.byte_size > 512.megabytes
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
