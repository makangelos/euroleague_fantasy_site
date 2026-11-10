module Fantasy
  # EuroLeague Fantasy Challenge API (fantaking-api.dunkest.com). Needs the user's own session
  # token in FANTASY_API_TOKEN (see README); never stores credentials.
  class Client
    BASE = "https://fantaking-api.dunkest.com/api/v1"
    LEAGUE_ID = 10      # EuroLeague
    CLASSIC_MODE = 1

    class TokenMissing < StandardError; end
    class TokenRejected < StandardError; end

    def self.configured?
      ENV["FANTASY_API_TOKEN"].present?
    end

    def initialize(token: ENV["FANTASY_API_TOKEN"], pause: 0.2)
      raise TokenMissing, "FANTASY_API_TOKEN is not set in .env" if token.blank?

      @http = HttpJson.new(BASE, headers: { "Authorization" => "Bearer #{token}" }, pause: pause)
    end

    # current_players_list_id, current_competition_id, current_matchday {id, number}, teams, ...
    def league_config
      get("/leagues/#{LEAGUE_ID}/config").fetch("data")
    end

    def players(players_list_id, matchday_id)
      get("/players-lists/#{players_list_id}/matchdays/#{matchday_id}/players",
          per_page: 1000, page: 1, sort_by: "quotation", sort_order: "desc").fetch("data")
    end

    # Per-matchday table rows incl. that matchday's price ("quotation") and change ("plus").
    def stats_table(competition_id, matchday_id)
      rows = []
      columns = nil
      page = 1
      loop do
        body = get("/competitions/#{competition_id}/stats/players/table", stats_type: "tot", matchdays: matchday_id, page: page)
        columns ||= body.dig("data", "columns")
        rows.concat(body.dig("data", "players"))
        break if page >= body.dig("meta", "last_page").to_i

        page += 1
      end
      rows.map { |row| { "id" => row["id"] }.merge(columns.zip(row["row"]).to_h) }
    end

    def fantasy_teams
      get("/user/fantasy-teams", league: LEAGUE_ID, game_mode: CLASSIC_MODE).fetch("data")
    end

    def fantasy_team_matchday(team_id, matchday_id)
      get("/fantasy-teams/#{team_id}/matchdays/#{matchday_id}").fetch("data")
    end

    def roster(team_id, matchday_id)
      get("/fantasy-teams/#{team_id}/matchdays/#{matchday_id}/roster").fetch("data")
    end

    private

    def get(path, params = {})
      @http.get(path, params)
    rescue HttpJson::Error => e
      raise TokenRejected, "The fantasy API rejected the token (HTTP #{e.status}). Copy a fresh one into .env." if e.status == 401

      raise
    end
  end
end
