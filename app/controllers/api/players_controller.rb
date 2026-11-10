module Api
  class PlayersController < ApplicationController
    def index
      render json: PlayerTable.cached
    end
  end
end
