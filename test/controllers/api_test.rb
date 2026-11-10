require "test_helper"

class ApiTest < ActionDispatch::IntegrationTest
  test "page shell and players JSON" do
    team = Team.create!(code: "AAA", tv_code: "AAA", name: "Team A")
    Player.create!(name: "Someone", team: team, position: "G", credits: 5)

    get root_path
    assert_response :success
    assert_match "player-table", response.body

    get api_players_path
    assert_response :success
    row = response.parsed_body["rows"].sole
    expected = %w[name position team credits status ppc fpa l5_fpa l3_fpa next_opponent oe l5_oe l3_oe]
    assert_equal expected.sort, (row.keys & expected).sort
  end

  test "sync can be started and polled" do
    post api_sync_path
    assert_response :accepted
    get api_sync_path
    assert_response :success
    assert_includes response.parsed_body.keys, "running"
  end
end
