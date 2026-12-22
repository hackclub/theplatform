# == Schema Information
#
# Table name: game_pauses
# Database name: primary
#
#  id         :bigint           not null, primary key
#  ended_at   :datetime
#  note       :string
#  started_at :datetime         not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#
class GamePause < ApplicationRecord
  validates :started_at, presence: true
  validate :ended_at_after_started_at

  scope :ongoing, -> { where(ended_at: nil) }
  scope :completed, -> { where.not(ended_at: nil) }

  def ongoing?
    ended_at.nil?
  end

  def duration_seconds
    (ended_at || Time.now) - started_at
  end

  # Returns total seconds of pause time overlapping with [window_start, window_end],
  # merging any overlapping pause intervals to avoid double-counting.
  def self.total_paused_seconds(window_start, window_end, pauses = all)
    return 0 if window_start >= window_end

    intervals = pauses
      .map { |p| [ p.started_at, p.ended_at || window_end ] }
      .select { |s, e| s < window_end && e > window_start }
      .sort_by(&:first)

    merged = []
    intervals.each do |s, e|
      if merged.empty? || merged.last[1] < s
        merged << [ s, e ]
      else
        merged.last[1] = [ merged.last[1], e ].max
      end
    end

    merged.sum do |s, e|
      overlap_s = [ s, window_start ].max
      overlap_e = [ e, window_end ].min
      [ overlap_e - overlap_s, 0 ].max
    end
  end

  private

  def ended_at_after_started_at
    return unless ended_at.present? && started_at.present?
    errors.add(:ended_at, "must be after started at") if ended_at <= started_at
  end
end
