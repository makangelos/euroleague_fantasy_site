module Api
  class PlayersController < ApplicationController
    allow_unauthenticated_access

    def index
      render json: PlayerTable.cached
    end
  end
end
