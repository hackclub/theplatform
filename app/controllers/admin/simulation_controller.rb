class Admin::SimulationController < Admin::BaseController
  before_action :load_run, only: [ :pause, :resume, :stop ]

  def show
    @run     = SimulationRun.current || SimulationRun.new(
      speed_multiplier: 1, approval_mode: "auto_instant",
      approval_rate: 0.9, auto_delay_seconds: 120
    )
    @clients = @run.persisted? ? @run.simulation_clients.includes(:user, :team, :target_zone).order(:id) : []
    @events  = @run.persisted? ? @run.simulation_events.order(occurred_at: :desc).limit(50) : []
    @clients_by_team = @clients.group_by(&:team_id)
  end

  def start
    existing = SimulationRun.active.first
    if existing
      redirect_to admin_simulation_path, alert: "A simulation is already running. Stop it first."
      return
    end

    run = SimulationRun.create!(
      speed_multiplier:              params[:speed_multiplier].to_i.clamp(1, 30),
      approval_mode:                 params[:approval_mode].presence_in(%w[auto_instant auto_delayed manual]) || "auto_instant",
      approval_rate:                 params[:approval_rate].to_f.clamp(0, 1),
      auto_delay_seconds:            params[:auto_delay_seconds].to_i.clamp(0, 3600)
    )

    # Attach existing seeded simulation users as clients
    sim_users = User.where(simulation_user: true).includes(:team).select { |u| u.team&.simulation_team? }
    if sim_users.empty?
      run.destroy
      redirect_to admin_simulation_path, alert: "No simulation users found. Run `rails simulation:seed` first."
      return
    end

    sim_users.each do |user|
      run.simulation_clients.create!(
        user:    user,
        team:    user.team,
        state:   "at_base",
        aggression:           rand.round(2),
        patience:             rand.round(2),
        travel_range_km:      (0.2 + rand * 2.8).round(2),
        challenge_preference: rand.round(2),
        activity_level:       (0.3 + rand * 0.7).round(2),
        fight_back:           rand.round(2)
      )
    end

    result = Simulation::Runner.start(run_id: run.id)
    if result[:ok]
      redirect_to admin_simulation_path, notice: "Simulation started with #{sim_users.size} clients."
    else
      run.destroy
      redirect_to admin_simulation_path, alert: "Failed to start: #{result[:error]}"
    end
  end

  def pause
    result = Simulation::Runner.pause
    if result[:ok]
      redirect_to admin_simulation_path, notice: "Simulation paused."
    else
      redirect_to admin_simulation_path, alert: result[:error]
    end
  end

  def resume
    result = Simulation::Runner.resume
    if result[:ok]
      redirect_to admin_simulation_path, notice: "Simulation resumed."
    else
      redirect_to admin_simulation_path, alert: result[:error]
    end
  end

  def stop
    result = Simulation::Runner.stop
    if result[:ok]
      redirect_to admin_simulation_path, notice: "Simulation stopped."
    else
      redirect_to admin_simulation_path, alert: result[:error]
    end
  end

  def events
    run = SimulationRun.current
    if run
      events = run.simulation_events.order(occurred_at: :desc).limit(50)
      render json: events.map { |e|
        {
          id:         e.id,
          type:       e.event_type,
          message:    e.message,
          occurred_at: e.occurred_at.strftime("%H:%M:%S"),
          icon:       e.icon,
          client_name: e.simulation_client&.display_name
        }
      }
    else
      render json: []
    end
  end

  def update_client
    client = SimulationClient.find(params[:id])
    attrs  = {}
    attrs[:state]                = params[:state]                if params[:state].present?
    attrs[:overridden]           = params[:overridden]           if params[:overridden].present?
    attrs[:override_instruction] = params[:override_instruction] if params[:override_instruction].present?

    if client.update(attrs)
      render json: { ok: true }
    else
      render json: { ok: false, errors: client.errors.full_messages }, status: :unprocessable_entity
    end
  end

  private

  def load_run
    @run = SimulationRun.current
    redirect_to admin_simulation_path, alert: "No active simulation." unless @run
  end
end
