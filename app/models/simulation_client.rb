class SimulationClient < ApplicationRecord
  belongs_to :simulation_run
  belongs_to :user
  belongs_to :team
  belongs_to :target_zone, class_name: "Zone", optional: true

  STATES = %w[at_base traveling at_zone photographing waiting_review celebrating reacting rage_quit idle].freeze

  scope :active, -> { where.not(state: "idle") }

  def display_name
    user.display_name
  end

  def state_color
    {
      "at_base"        => "gray",
      "traveling"      => "blue",
      "at_zone"        => "yellow",
      "photographing"  => "orange",
      "waiting_review" => "purple",
      "celebrating"    => "green",
      "reacting"       => "cyan",
      "rage_quit"      => "red",
      "idle"           => "slate"
    }.fetch(state, "gray")
  end

  def target_label
    target_zone&.name || "—"
  end
end
