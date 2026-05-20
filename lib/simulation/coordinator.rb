require "concurrent"

module Simulation
  class Coordinator
    MAX_THREADS = 90

    def initialize(run)
      @run          = run
      @stop_flag    = Concurrent::AtomicBoolean.new(false)
      @pool         = Concurrent::FixedThreadPool.new(MAX_THREADS)
      @team_mutexes = {}   # team_id => Mutex
      @reservations = {}   # zone_id => sim_client_id (shared across team threads)
      @res_mutex    = Mutex.new
    end

    def start
      @run.update!(status: :running, started_at: Time.current)
      @run.log_event("info", "Simulation started — #{@run.simulation_clients.count} clients, #{@run.speed_multiplier}x speed, #{@run.approval_mode} approval")

      @run.simulation_clients.includes(:user, :team).each do |sc|
        team_res = team_reservation_map(sc.team_id)
        @pool.post do
          client = Simulation::Client.new(sc)
          sm     = Simulation::StateMachine.new(client, @stop_flag, team_res)
          sm.run
        end
      end

      start_auto_admin if @run.approval_mode != "manual"
      start_simtime_updater
    end

    def pause
      run = fresh_run
      run.update!(status: :paused, simulated_time_offset_seconds: run.simulated_elapsed_seconds)
      run.log_event("info", "Simulation paused")
    end

    def resume
      run = fresh_run
      run.update!(status: :running, started_at: Time.current, simulated_time_offset_seconds: run.simulated_time_offset_seconds)
      run.log_event("info", "Simulation resumed")
    end

    def stop
      @stop_flag.make_true
      run = fresh_run
      run.update!(status: :stopped, simulated_time_offset_seconds: run.simulated_elapsed_seconds)
      run.log_event("info", "Simulation stopped")
      @pool.shutdown
      @pool.wait_for_termination(10)
    end

    private

    def team_reservation_map(team_id)
      @team_mutexes[team_id] ||= Mutex.new
      # Returns a thread-safe wrapper hash scoped to this team
      # (all team members share the same Reservation object)
      @reservations[team_id] ||= {}
    end

    def start_auto_admin
      run_id = @run.id
      @pool.post do
        loop do
          break if @stop_flag.true?

          run = SimulationRun.find(run_id)
          break unless run.running?

          Submission.pending.where.not(team_id: nil).order(created_at: :asc).limit(20).each do |sub|
            next if sub.reviewed_at.present?

            if run.approval_auto_delayed?
              sim_age = (Time.current - sub.created_at) * run.speed_multiplier
              next if sim_age < run.auto_delay_seconds
            end

            if rand < run.approval_rate
              approve(sub, run)
            else
              reject(sub, run)
            end
          end

          sleep(5.0 / run.speed_multiplier)
        end
      end
    end

    def fresh_run
      SimulationRun.find(@run.id)
    end

    def approve(sub, run)
      ActiveRecord::Base.transaction do
        reviewer = User.admins.first
        sub.update!(status: :approved, reviewed_at: Time.current, reviewed_by_user: reviewer)

        if sub.zone_id?
          zone      = sub.zone
          zone.update!(status: :claimed)
          last_claim = zone.claims.last
          claim      = zone.claims.create!(team: sub.team, submission: sub)
          last_claim.update!(stealing_claim: claim) if last_claim.present?

          Submission.pending
                    .where(zone_id: zone.id)
                    .where.not(id: sub.id)
                    .update_all(
                      status:              Submission.statuses[:rejected],
                      rejection_reason:    "A submission from before yours was approved",
                      reviewed_at:         Time.current,
                      reviewed_by_user_id: reviewer&.id
                    )

          stolen = last_claim.present? ? " (stolen from #{last_claim.team.name})" : ""
          run.log_event("zone_claimed", "#{sub.team.name} claimed #{zone.name}#{stolen}")
        else
          run.log_event("approval", "#{sub.team.name} completed \"#{sub.effective_challenge.title}\"")
        end
      end
    rescue ActiveRecord::RecordInvalid => e
      run.log_event("error", "Auto-approve failed: #{e.message}")
    end

    def reject(sub, run)
      ActiveRecord::Base.transaction do
        reviewer = User.admins.first
        sub.update!(status: :rejected, rejection_reason: "Rejected by simulation auto-admin",
                    reviewed_at: Time.current, reviewed_by_user: reviewer)

        if sub.zone_id?
          zone      = sub.zone
          remaining = Submission.pending.where(zone_id: zone.id).where.not(id: sub.id).exists?
          zone.update!(status: :unclaimed) if zone.claims.empty? && !remaining
          zone.update!(status: :claimed)   if zone.claims.any? && !remaining
        end

        run.log_event("rejection", "#{sub.team.name} submission rejected (auto-admin)")
      end
    rescue ActiveRecord::RecordInvalid => e
      run.log_event("error", "Auto-reject failed: #{e.message}")
    end

    def start_simtime_updater
      run_id = @run.id
      @pool.post do
        tick = 0
        loop do
          break if @stop_flag.true?
          sleep 5
          run = SimulationRun.find(run_id)
          break unless run.running?
          run.update_columns(simulated_time_offset_seconds: run.simulated_elapsed_seconds)
          run.trim_events if (tick += 1) % 12 == 0  # every ~60s
        end
      end
    end
  end
end
