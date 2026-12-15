# Local development only: the published site is static (bin/rails site:build), with the same two paths.
Rails.application.routes.draw do
  root "pages#index"
  get "players.json" => "players#index", as: :players_data

  get "up" => "rails/health#show", as: :rails_health_check
end
