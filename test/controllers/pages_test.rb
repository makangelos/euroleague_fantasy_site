require "test_helper"

class PagesTest < ActionDispatch::IntegrationTest
  test "page shell and players.json" do
    team = Team.create!(code: "AAA", tv_code: "AAA", name: "Team A")
    Player.create!(name: "Someone", team: team, position: "G", credits: 5)

    get root_path
    assert_response :success
    assert_match 'data-player-table-players-url-value="players.json"', response.body

    get players_data_path
    assert_response :success
    assert_includes response.parsed_body.keys, "updated_at"
    row = response.parsed_body["rows"].sole
    expected = %w[name position team credits status ppc fpa l5_fpa l3_fpa dnp next_opponent oe l5_oe l3_oe ope l5_ope l3_ope]
    assert_equal expected.sort, (row.keys & expected).sort
  end

  test "there is nothing to sign in to or refresh from the page" do
    get root_path
    assert_select "button", text: "Refresh data", count: 0
    assert_select "a", text: "Sign in", count: 0
  end
end
