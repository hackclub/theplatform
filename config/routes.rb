Rails.application.routes.draw do
  namespace :api do
    namespace :internal do
      post :authorize, to: "authorizations#create"
    end
  end

  delete "/logout", to: "sessions#destroy", as: :logout
  get "/login", to: "static_pages#login", as: :login
  root "static_pages#home", as: :root
  post "/auth/hack_club", as: :hack_club_auth
  get "/map", to: "static_pages#map"
  get "/schedule", to: "schedule#index", as: :schedule
  resources :submissions, only: [ :create ]
  resources :users,  only: [ :show ]
  resources :houses, only: [ :show ]
  resources :teams,  only: [ :show ]
  resource :location_pings, only: [ :create ]

  if Rails.env.development? && ENV["SIMULATION_ENABLED"] == "1"
    post   "/simulation/login",          to: "simulation#login"
    delete "/simulation/logout",         to: "simulation#logout"
    post   "/simulation/location_ping",  to: "simulation#location_ping"
  end

  namespace :admin do
    resource :simulation, only: [ :show ] do
      post  :start
      post  :pause
      post  :resume
      post  :stop
      get   :events
      patch "clients/:id", to: "simulation#update_client", as: :update_client
    end

    root to: "users#index"
    resources :users, only: [] do
      collection do
        post :import
      end
    end
    resources :challenges
    resources :houses
    resources :teams
    resources :zones, only: [ :index, :show, :edit, :update, :destroy, :create ] do
      collection do
        post :import
        get  :export
        get  :map_editor
      end
    end
    resources :submissions, only: [ :index, :update ]
    resources :versions, only: [ :index ]
    resource :settings, only: [ :show ] do
      get  :export
      post :import
    end
  end
  get "/auth/hack_club/callback", to: "sessions#create"
  get "/auth/failure", to: "sessions#failure"
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
end
