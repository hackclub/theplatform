class SimulationEvent < ApplicationRecord
  belongs_to :simulation_run
  belongs_to :simulation_client, optional: true

  EVENT_TYPES = %w[
    location_ping submission approval rejection
    zone_claimed zone_stolen state_change error info
  ].freeze

  def icon
    {
      "location_ping" => "📍",
      "submission"    => "📸",
      "approval"      => "✅",
      "rejection"     => "❌",
      "zone_claimed"  => "🏁",
      "zone_stolen"   => "⚡",
      "state_change"  => "↗",
      "error"         => "💥",
      "info"          => "ℹ"
    }.fetch(event_type, "•")
  end
end
