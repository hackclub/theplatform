module Simulation
  class Runner
    @@instance = nil
    @@mutex    = Mutex.new

    def self.start(run_id:)
      @@mutex.synchronize do
        if @@instance
          return { ok: false, error: "A simulation is already running. Stop it first." }
        end

        run = SimulationRun.find(run_id)
        coordinator = Coordinator.new(run)

        Thread.new do
          coordinator.start
          @@mutex.synchronize { @@instance = nil }
        end

        @@instance = coordinator
        { ok: true }
      end
    end

    def self.pause
      @@mutex.synchronize do
        return { ok: false, error: "No running simulation" } unless @@instance
        @@instance.pause
        { ok: true }
      end
    end

    def self.resume
      @@mutex.synchronize do
        return { ok: false, error: "No running simulation" } unless @@instance
        @@instance.resume
        { ok: true }
      end
    end

    def self.stop
      @@mutex.synchronize do
        return { ok: false, error: "No running simulation" } unless @@instance
        @@instance.stop
        @@instance = nil
        { ok: true }
      end
    end

    def self.running?
      @@instance.present?
    end
  end
end
