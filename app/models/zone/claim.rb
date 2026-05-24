# == Schema Information
#
# Table name: zone_claims
# Database name: primary
#
#  id                :bigint           not null, primary key
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  stealing_claim_id :bigint
#  submission_id     :bigint           not null
#  team_id           :bigint           not null
#  zone_id           :bigint           not null
#
# Indexes
#
#  index_zone_claims_on_stealing_claim_id  (stealing_claim_id)
#  index_zone_claims_on_submission_id      (submission_id)
#  index_zone_claims_on_team_id            (team_id)
#  index_zone_claims_on_zone_id            (zone_id)
#
class Zone
  class Claim < ApplicationRecord
    belongs_to :zone
    belongs_to :team
    belongs_to :submission
    belongs_to :stealing_claim, optional: true, class_name: "Zone::Claim"
    has_one :stolen_from, class_name: "Zone::Claim", foreign_key: :stealing_claim_id, inverse_of: :stealing_claim

    validate :stealing_claim_is_for_same_zone
    validate :submission_is_approved
    validate :submission_matches_team
    validate :submission_matches_zone

    scope :active, -> { where(stealing_claim_id: nil) }

    after_create_commit do
      next if GameSetting.instance.read_only? || GameSetting.instance.night_mode?

      team.users.each do |user|
        Notification.create!(user:, notifiable: self, message: "Your team has claimed #{zone.name}! #{zone.name} will now award your team #{zone.effective_points_per_hour} pts/hr.", link: Rails.application.routes.url_helpers.root_url)
      end

      if stolen_from.present?
        stolen_from.team.users.each do |user|
          Notification.create!(user:, notifiable: self, message: "#{team.name} has stolen #{zone.name} from your team!")
        end
      end
    end

    def claim_start
      submission.reviewed_at
    end

    def claim_end
      stealing_claim&.claim_start
    end

    def duration_seconds
      setting = GameSetting.instance
      effective_now = if setting.points_frozen?
        setting.points_frozen_at
      elsif setting.night_mode?
        setting.night_mode_started_at
      else
        Time.now
      end
      [ (claim_end || effective_now) - claim_start, 0 ].max
    end

    def points
      zone_claims = zone.claims.order(created_at: :asc).to_a
      pts = zone_claims.first == self ? zone.challenge.value : 0
      pts += ((duration_seconds / 3600) * zone.effective_points_per_hour(claim_index: zone_claims.index(self))).round
      pts
    end

    private

    def stealing_claim_is_for_same_zone
      if stealing_claim.present? && stealing_claim.zone != zone
        errors.add(:stealing_claim, "zone must be the same zone")
      end
    end

    def submission_is_approved
      unless submission.approved?
        errors.add(:submission, "must be approved")
      end
    end

    def submission_matches_team
      unless submission.team == team
        errors.add(:submission, "must match team")
      end
    end

    def submission_matches_zone
      unless submission.zone == zone
        errors.add(:submission, "must match zone")
      end
    end
  end
end
