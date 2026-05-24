class Admin::GamePausesController < Admin::BaseController
  def index
    @game_pauses = GamePause.order(started_at: :desc)
    @new_pause = GamePause.new
  end

  def create
    @game_pause = GamePause.new(game_pause_params)
    if @game_pause.save
      redirect_to admin_game_pauses_path, notice: "Pause added."
    else
      @game_pauses = GamePause.order(started_at: :desc)
      @new_pause = @game_pause
      render :index, status: :unprocessable_entity
    end
  end

  def update
    @game_pause = GamePause.find(params[:id])
    if @game_pause.update(game_pause_params)
      redirect_to admin_game_pauses_path, notice: "Pause updated."
    else
      @game_pauses = GamePause.order(started_at: :desc)
      @new_pause = GamePause.new
      render :index, status: :unprocessable_entity
    end
  end

  def destroy
    GamePause.find(params[:id]).destroy
    redirect_to admin_game_pauses_path, notice: "Pause removed."
  end

  def close
    pause = GamePause.find(params[:id])
    pause.update!(ended_at: Time.current)
    redirect_to admin_game_pauses_path, notice: "Pause closed at #{Time.current.strftime('%H:%M:%S')}."
  end

  private

  def game_pause_params
    params.require(:game_pause).permit(:started_at, :ended_at, :note)
  end
end
