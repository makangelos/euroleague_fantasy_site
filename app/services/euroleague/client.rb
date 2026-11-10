module Euroleague
  # Public EuroLeague data: schedule/results and per-game stats (api-live.euroleague.net), plus the
  # live box score (live.euroleague.net), which is stricter about rate limits.
  class Client
    API = "https://api-live.euroleague.net"
    LIVE = "https://live.euroleague.net"

    def initialize(pause: 0.3, boxscore_source: :api)
      @api = HttpJson.new(API, pause: pause)
      @live = HttpJson.new(LIVE, pause: pause)
      @boxscore_source = boxscore_source
    end

    def rounds(season_code)
      @api.get("/v2/competitions/E/seasons/#{season_code}/rounds").fetch("data")
    end

    def games(season_code)
      @api.get("/v2/competitions/E/seasons/#{season_code}/games").fetch("data")
    end

    # Box score in the live.euroleague.net format ("Stats" => [{ "Coach", "PlayersStats" }]).
    def boxscore(season_code, game_code)
      return @live.get("/api/Boxscore", gamecode: game_code, seasoncode: season_code) if @boxscore_source == :live

      self.class.boxscore_from_game_stats(@api.get("/v2/competitions/E/seasons/#{season_code}/games/#{game_code}/stats"))
    rescue HttpJson::NotJson
      @live.get("/api/Boxscore", gamecode: game_code, seasoncode: season_code)
    end

    # Converts api-live game stats into the live box score shape used by Sync::Boxscores.
    def self.boxscore_from_game_stats(data)
      stats = %w[local road].map do |side|
        block = data.fetch(side)
        club = block.fetch("players").filter_map { |entry| entry.dig("player", "club") }.first || {}
        team_code = club["code"]
        {
          "Team" => club["name"],
          "Coach" => block.dig("coach", "name"),
          "PlayersStats" => block.fetch("players").map { |entry| player_row(entry, team_code) }
        }
      end
      { "Stats" => stats }
    end

    def self.player_row(entry, team_code)
      s = entry.fetch("stats")
      seconds = s["timePlayed"].to_i
      {
        "Player_ID" => "P#{entry.dig('player', 'person', 'code')}",
        "Player" => entry.dig("player", "person", "name"),
        "Team" => team_code,
        "IsStarter" => s["startFive"] ? 1 : 0,
        "Minutes" => seconds.positive? ? format("%d:%02d", seconds / 60, seconds % 60) : "DNP",
        "Points" => s["points"].to_i,
        "FieldGoalsMade2" => s["fieldGoalsMade2"].to_i, "FieldGoalsAttempted2" => s["fieldGoalsAttempted2"].to_i,
        "FieldGoalsMade3" => s["fieldGoalsMade3"].to_i, "FieldGoalsAttempted3" => s["fieldGoalsAttempted3"].to_i,
        "FreeThrowsMade" => s["freeThrowsMade"].to_i, "FreeThrowsAttempted" => s["freeThrowsAttempted"].to_i,
        "OffensiveRebounds" => s["offensiveRebounds"].to_i, "DefensiveRebounds" => s["defensiveRebounds"].to_i,
        "TotalRebounds" => s["totalRebounds"].to_i, "Assistances" => s["assistances"].to_i,
        "Steals" => s["steals"].to_i, "Turnovers" => s["turnovers"].to_i,
        "BlocksFavour" => s["blocksFavour"].to_i, "BlocksAgainst" => s["blocksAgainst"].to_i,
        "FoulsCommited" => s["foulsCommited"].to_i, "FoulsReceived" => s["foulsReceived"].to_i,
        "Valuation" => s["valuation"].to_i
      }
    end
  end
end
