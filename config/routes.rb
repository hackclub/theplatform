Rails.application.routes.draw do
  namespace :api do
    namespace :internal do
      post :authorize,       to: "authorizations#create"
      post :authorize_batch, to: "authorizations#batch"
      get  :stub_hca_ids,    to: "authorizations#stub_hca_ids"
    end
  end

  delete "/logout", to: "sessions#destroy", as: :logout
  get "/login", to: "static_pages#login", as: :login
  root "static_pages#home", as: :root
  post "/auth/hack_club", as: :hack_club_auth
  get "/map", to: "static_pages#map"
  post "/map/refresh_airtag", to: "static_pages#refresh_airtag", as: :refresh_airtag
  get "/schedule", to: "schedule#index", as: :schedule
  get "/leaderboard", to: "static_pages#leaderboard", as: :leaderboard
  resources :submissions, only: [ :index, :create, :update ] do
    collection { get :export }
  end
  resources :users,  only: [ :show ]
  resources :houses, only: [ :show ]
  resources :teams, only: [ :show, :edit, :update ] do
    resources :point_adjustments, only: [ :create, :destroy ]
  end
  resource :location_pings, only: [ :create ]
  resources :team_check_ins, only: [ :new, :create ]

  namespace :admin do
    root to: "users#index"
    resource :impersonation, only: [ :create, :destroy ]
    resources :users, only: [ :destroy, :edit, :update ] do
      collection do
        post :import
        post :sync_profiles
        post :create_admin
        delete :purge_stubs
      end
    end
    resources :challenges do
      collection do
        get  :export
        post :import
      end
    end
    resources :houses
    resources :teams do
      member do
        post :refresh_airtag
      end
      resources :point_adjustments, only: [ :create, :destroy ]
    end
    resources :zones, only: [ :index, :show, :edit, :update, :destroy, :create ] do
      collection do
        post :import
        get  :export
        get  :map_editor
      end
    end
    resources :submissions, only: [ :index, :show, :update ] do
      member { post :disqualify }
      collection { post :destroy_duplicates }
    end
    resources :check_ins, only: [ :index, :show ]
    resources :debug, only: [ :index ] do
      collection do
        post :mock_check_in
        post :clear_reminder_cache
        post :trigger_reminders
        post :send_test_reminder
        post :set_debug_check_in
        delete :clear_debug_check_in
        post :set_mock_live_event
        delete :clear_mock_live_event
        post :test_r2_upload
      end
    end
    resources :versions, only: [ :index ]
    resources :location_debug, only: [ :index ]
    resources :airtag_logs, only: [ :index ] do
      collection do
        post :refresh
      end
    end
    resource :settings, only: [ :show, :update ] do
      get  :export
      post :import
    end
    resources :map_pins, only: [ :index, :create, :destroy ]
    resources :game_pauses, only: [ :index, :create, :update, :destroy ] do
      member { post :close }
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
