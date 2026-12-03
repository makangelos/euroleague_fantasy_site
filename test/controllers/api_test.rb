require "test_helper"

class ApiTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  test "page shell and players JSON" do
    team = Team.create!(code: "AAA", tv_code: "AAA", name: "Team A")
    Player.create!(name: "Someone", team: team, position: "G", credits: 5)

    get root_path
    assert_response :success
    assert_match "player-table", response.body

    get api_players_path
    assert_response :success
    row = response.parsed_body["rows"].sole
    expected = %w[name position team credits status ppc fpa l5_fpa l3_fpa dnp next_opponent oe l5_oe l3_oe ope l5_ope l3_ope]
    assert_equal expected.sort, (row.keys & expected).sort
  end

  test "only the admin can start a sync; anyone can poll its status" do
    assert_no_enqueued_jobs(only: SyncJob) { post api_sync_path }
    assert_response :unauthorized
    get api_sync_path
    assert_response :success
    assert_includes response.parsed_body.keys, "running"
    refute_includes response.parsed_body.keys, "runs"

    sign_in_as users(:viewer)
    assert_no_enqueued_jobs(only: SyncJob) { post api_sync_path }
    assert_response :unauthorized

    sign_in_as users(:admin)
    assert_enqueued_with(job: SyncJob) { post api_sync_path }
    assert_response :accepted
    get api_sync_path
    assert_includes response.parsed_body.keys, "runs"
  end

  test "the Refresh button is only shown to the admin" do
    get root_path
    assert_select "a", text: "Sign in"
    assert_select "button", text: "Refresh data", count: 0

    sign_in_as users(:admin)
    get root_path
    assert_select "button", text: "Refresh data"
    assert_select "button", text: "Sign out"
  end
end
