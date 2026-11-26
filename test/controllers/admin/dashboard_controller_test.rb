require "test_helper"

class Admin::DashboardControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  test "admin can get dashboard" do
    sign_in users(:two)

    get admin_root_url
    assert_response :success
  end

  test "student cannot get dashboard" do
    sign_in users(:one)

    get admin_root_url
    assert_redirected_to root_url
  end
end
