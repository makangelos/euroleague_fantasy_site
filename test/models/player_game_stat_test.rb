require "test_helper"

class PlayerGameStatTest < ActiveSupport::TestCase
  test "win bonus adds 10% of PIR's size, so negative PIR improves on a win" do
    assert_equal 11.0, PlayerGameStat.fantasy_score(pir: 10, team_won: true)
    assert_equal(-0.9, PlayerGameStat.fantasy_score(pir: -1, team_won: true))
    assert_equal(-1.0, PlayerGameStat.fantasy_score(pir: -1, team_won: false))
  end
end
