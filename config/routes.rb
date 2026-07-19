Rails.application.routes.draw do
  resource :session
  resources :passwords, param: :token
  resource :registration, only: %i[new create]
  resource :settings, only: %i[show update destroy]
  get "language", to: "languages#update", as: :language_preference
  get "language/:locale", to: "languages#update", as: :language
  resources :readings, except: :show
  resource :statistics, only: :show
  get "exports/readings", to: "exports#readings", defaults: { format: :csv }, as: :readings_export
  resources :measurement_series, only: %i[create show destroy] do
    patch :finish, on: :member
  end
  resources :tags, except: :show
  resources :recognition_attempts, only: %i[new create show destroy] do
    post :confirm, on: :member
  end

  get "up" => "rails/health#show", as: :rails_health_check
  root "dashboard#show"
end
