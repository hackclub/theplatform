class Admin::HousesController < Admin::BaseController
  before_action :set_house, only: [ :edit, :update, :destroy ]
  before_action :load_form_data, only: [ :new, :edit, :create, :update ]

  def index
    @houses = House.includes(:teams).order(:name)
  end

  def new
    @house = House.new
  end

  def create
    @house = House.new(house_params)
    if @house.save
      redirect_to admin_houses_path, notice: "House created."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit; end

  def update
    if @house.update(house_params)
      redirect_to admin_houses_path, notice: "House updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @house.destroy
    redirect_to admin_houses_path, notice: "House deleted."
  end

  private

  def set_house
    @house = House.find(params[:id])
  end

  def house_params
    params.require(:house).permit(:name, :color, :head_of_house_id)
  end

  def load_form_data
    @users = User.includes(:team).all.sort_by(&:display_name)
  end
end
