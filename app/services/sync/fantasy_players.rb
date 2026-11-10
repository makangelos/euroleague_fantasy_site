module Sync
  # Pulls the fantasy game's player list (credits, positions, injury flags) and links each entry
  # to the EuroLeague player seen in game stats.
  class FantasyPlayers
    POSITIONS = { "Guard" => "G", "Forward" => "F", "Center" => "C", "Head Coach" => "HC" }.freeze

    def initialize(client: Fantasy::Client.new)
      @client = client
    end

    def call
      config = @client.league_config
      list = @client.players(config.fetch("current_players_list_id"), config.dig("current_matchday", "id"))
      Player.transaction do
        Player.where.not(fantasy_player_id: nil).update_all(active: false) # gone from the list = no longer listed
        list.each { |data| upsert(data) }
      end
      linked = link_duplicates
      "#{list.size} fantasy players, #{linked} linked by name"
    end

    private

    def upsert(data)
      team = Team.find_by(tv_code: data.dig("team", "abbreviation"))
      position = POSITIONS.fetch(data.dig("position", "name"))
      name = "#{data['first_name']} #{data['last_name']}".squish
      player = Player.find_by(fantasy_player_id: data["id"]) || match(name, team, position) || Player.new(name: name)
      player.update!(
        fantasy_player_id: data["id"], name: name, first_name: data["first_name"], last_name: data["last_name"],
        team: team || player.team, position: position, credits: data["quotation"],
        injured: data["is_injured"] == true, probability_of_playing: data["probability_of_playing"], active: true
      )
    end

    def match(name, team, position)
      candidates = Player.where(fantasy_player_id: nil)
      candidates = position == "HC" ? candidates.coaches : candidates.where(position: [ nil, "G", "F", "C" ])
      normalized = Player.normalize_name(name)
      candidates.find_by(team: team, normalized_name: normalized) || candidates.find_by(normalized_name: normalized) ||
        unique_last_name(candidates.where(team: team), normalized.split.last)
    end

    def unique_last_name(scope, last)
      hits = scope.select { |player| player.normalized_name.split.last == last }
      hits.one? ? hits.first : nil
    end

    # A fantasy-only row and a stats-only row of the same person (created in either order) are merged.
    def link_duplicates
      Player.where(el_person_code: nil).where.not(fantasy_player_id: nil).count do |fantasy_only|
        stats_only = Player.where(fantasy_player_id: nil).where.not(el_person_code: nil)
        stats_only = fantasy_only.coach? ? stats_only.coaches : stats_only.where(position: [ nil, "G", "F", "C" ])
        found = stats_only.find_by(normalized_name: fantasy_only.normalized_name) ||
                unique_last_name(stats_only.where(team: fantasy_only.team), fantasy_only.normalized_name.split.last)
        found ? (fantasy_only.absorb!(found) || true) : false
      end
    end
  end
end
