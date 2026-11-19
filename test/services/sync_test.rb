require "test_helper"

class SyncTest < ActiveSupport::TestCase
  FANTASY = "https://fantaking-api.dunkest.com/api/v1"

  setup do
    stub_request(:get, "https://api-live.euroleague.net/v2/competitions/E/seasons/E2026/games")
      .to_return(body: fixture_json("el_games_E2026.json"))
    stub_request(:get, "https://api-live.euroleague.net/v2/competitions/E/seasons/E2026/games/1/stats")
      .to_return(body: fixture_json("el_game_stats_E2026_1.json"))
    @client = Euroleague::Client.new(pause: 0)
  end

  def import_game_one
    Sync::Schedule.new("E2026", client: @client).call
    Game.where.not(game_code: 1).update_all(played: false)
    Sync::GameStats.new("E2026", client: @client).call
  end

  test "imports schedule and game stats with fantasy scores and coach results" do
    import_game_one

    sleva = Player.find_by!(el_person_code: "P011927").player_game_stats.sole
    assert_equal 6, sleva.pir
    assert_equal 6.6, sleva.fantasy_score.to_f
    assert_equal({ -5 => 1, 10 => 1 }, CoachGameResult.pluck(:fantasy_score).map(&:to_i).tally)
    assert Game.find_by!(game_code: 1).stats_imported?
  end

  test "falls back to the live box score when api-live answers with XML" do
    stub_request(:get, "https://api-live.euroleague.net/v2/competitions/E/seasons/E2026/games/1/stats")
      .to_return(body: "<ClubsGameStatsModel/>", headers: { "Content-Type" => "application/xml" })
    stub_request(:get, %r{live\.euroleague\.net/api/Boxscore}).to_return(body: fixture_json("el_boxscore_E2026_1.json"))

    import_game_one

    assert_equal(-13, Player.find_by!(el_person_code: "P011157").player_game_stats.sole.pir)
  end

  test "fantasy sync links fantasy players to box-score players and sets credits and status" do
    Team.create!(code: "OLY", tv_code: "OLY", name: "Olympiacos")
    Player.create!(name: "Sasha Vezenkov", el_person_code: "P000001", team: Team.find_by!(code: "OLY"))
    stub_request(:get, "#{FANTASY}/leagues/10/config").to_return(body: fixture_json("fantasy_league_config.json"))
    stub_request(:get, %r{#{FANTASY}/players-lists/49/matchdays/1534/players}).to_return(body: fixture_json("fantasy_players_list.json"))

    Sync::FantasyPlayers.new(client: Fantasy::Client.new(token: "test", pause: 0)).call

    vezenkov = Player.find_by!(el_person_code: "P000001")
    assert_equal [ 3766, "F", 18.4, "available" ], [ vezenkov.fantasy_player_id, vezenkov.position, vezenkov.credits.to_f, vezenkov.status ]
    assert Player.listed.coaches.exists?
  end

  test "a fantasy player with an unknown position is skipped, not fatal" do
    stub_request(:get, "#{FANTASY}/leagues/10/config").to_return(body: fixture_json("fantasy_league_config.json"))
    list = JSON.parse(fixture_json("fantasy_players_list.json"))
    list["data"].first["position"] = { "name" => "Sixth Man" }
    stub_request(:get, %r{#{FANTASY}/players-lists/49/matchdays/1534/players}).to_return(body: list.to_json)

    message = Sync::FantasyPlayers.new(client: Fantasy::Client.new(token: "test", pause: 0)).call

    assert_match(/1 skipped \(unknown position: "Sixth Man"\)/, message)
    assert_equal list["data"].size - 1, Player.where.not(fantasy_player_id: nil).count
  end

  test "a failing step is recorded and the remaining steps still run" do
    steps = []
    fake = ->(name, result) { Class.new { define_method(:call) { steps << name; result.is_a?(Exception) ? raise(result) : result } } }
    token = ENV.delete("FANTASY_API_TOKEN") # skip the fantasy step
    stub_const(Sync, :Schedule, fake.call("schedule", "ok")) do
      stub_const(Sync, :GameStats, fake.call("game_stats", KeyError.new("boom"))) do
        stub_const(Sync, :Injuries, fake.call("injuries", "ok")) { Sync::All.new.call }
      end
    end
    ENV["FANTASY_API_TOKEN"] = token if token

    assert_equal %w[schedule game_stats injuries], steps
    assert_equal({ "schedule" => "succeeded", "game_stats" => "failed", "injuries" => "succeeded" },
                 SyncRun.pluck(:kind, :status).to_h)
    assert_equal "KeyError: boom", SyncRun.find_by!(kind: "game_stats").message
  end
end
