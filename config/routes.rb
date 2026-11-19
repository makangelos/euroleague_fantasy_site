Rails.application.routes.draw do
  resource :session
  root "pages#index"
  get "logs" => "logs#index", as: :logs

  namespace :api do
    resources :players, only: :index
    resource :sync, only: [ :show, :create ]
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
