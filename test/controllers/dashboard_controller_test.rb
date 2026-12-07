require "test_helper"

class DashboardControllerTest < ActionDispatch::IntegrationTest
  test "signed-out user is redirected to login" do
    get root_path

    assert_redirected_to new_session_path
  end

  test "signed-in ops manager and technician can view the dashboard" do
    %w[ops_manager admin technician].each do |role|
      user = create_user(role:)
      post session_path, params: { email: user.email, password: "test-password" }
      assert_redirected_to root_path

      get root_path

      assert_response :success
      assert_includes response.body, "Dashboard/Show"

      delete session_path
      assert_redirected_to new_session_path
    end
  end
end
