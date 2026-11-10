module Sync
  # Upserts teams and the season's games (incl. final scores) from the EuroLeague API.
  class Schedule
    TURN_TIME_ZONE = "Europe/Madrid"

    def initialize(season_code = Rails.configuration.x.season_code, client: Euroleague::Client.new)
      @season_code = season_code
      @client = client
    end

    def call
      games = @client.games(@season_code)
      games.each { |data| upsert_game(data) }
      "#{games.size} games, #{games.count { |g| g['played'] }} played"
    end

    private

    def upsert_game(data)
      starts_at = Time.zone.parse(data["utcDate"]) if data["utcDate"]
      played = data["played"] == true
      game = Game.find_or_initialize_by(season_code: @season_code, game_code: data["gameCode"])
      game.update!(
        round: data["round"],
        home_team: upsert_team(data.dig("local", "club")),
        away_team: upsert_team(data.dig("road", "club")),
        starts_at: starts_at,
        local_date: starts_at&.in_time_zone(TURN_TIME_ZONE)&.to_date,
        played: played,
        home_score: played ? data.dig("local", "score") : nil,
        away_score: played ? data.dig("road", "score") : nil,
        overtime: data.dig("local", "partials", "extraPeriods").present?
      )
    end

    def upsert_team(club)
      team = Team.find_or_initialize_by(code: club.fetch("code"))
      team.update!(name: club["name"], tv_code: club["tvCode"].presence || club["code"])
      team
    end
  end
end
