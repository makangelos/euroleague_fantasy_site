require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  test "sign-in page" do
    get new_session_path
    assert_response :success
  end

  test "signs in with the username" do
    post session_path, params: { username: "Admin", password: "password" }
    assert_redirected_to root_path
    assert cookies[:session_id].present?
  end

  test "wrong password" do
    post session_path, params: { username: "admin", password: "wrong" }
    assert_redirected_to new_session_path
    assert_nil cookies[:session_id]
  end

  test "sign out returns to the player table" do
    sign_in_as users(:admin)
    delete session_path
    assert_redirected_to root_path
    assert_empty cookies[:session_id]
  end
end
