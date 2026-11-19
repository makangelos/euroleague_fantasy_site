require "test_helper"

class LogsControllerTest < ActionDispatch::IntegrationTest
  setup do
    SyncRun.create!(kind: "fantasy", status: "failed", started_at: 1.hour.ago, finished_at: 1.hour.ago, message: "KeyError: boom")
    SyncRun.create!(kind: "injuries", status: "succeeded", started_at: 10.minutes.ago, finished_at: 9.minutes.ago, message: "111 entries")
  end

  test "visitors get 401, not a sign-in redirect" do
    get logs_path
    assert_response :unauthorized
    assert_select "h1", "Unauthorized access"
  end

  test "signed-in users who are not the admin get 401" do
    sign_in_as users(:viewer)
    get logs_path
    assert_response :unauthorized
  end

  test "the admin sees every sync step, or only the failed ones" do
    sign_in_as users(:admin)
    get logs_path
    assert_response :success
    assert_select "tbody tr", 2
    assert_select "td", "KeyError: boom"

    get logs_path(status: "failed")
    assert_select "tbody tr", 1
    assert_select "td", text: "111 entries", count: 0
  end

  test "the Logs button is only shown to the admin" do
    get root_path
    assert_select "a", text: "Logs", count: 0

    sign_in_as users(:viewer)
    get root_path
    assert_select "a", text: "Logs", count: 0
    assert_select "button", text: "Refresh data", count: 0

    sign_in_as users(:admin)
    get root_path
    assert_select "a[href=?]", logs_path, text: "Logs"
  end
end
