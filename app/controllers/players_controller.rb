# The table's data, at the same path as on the published site (where bin/rails site:build writes it as a file).
class PlayersController < ApplicationController
  def index
    render json: PlayerTable.cached
  end
end
