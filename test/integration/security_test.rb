require "test_helper"

class SecurityTest < ActionDispatch::IntegrationTest
  PASSWORD = "integration-test-password"

  test "an inactive account cannot sign in and loses access after deactivation" do
    user = users(:one)
    user.update!(password: PASSWORD, active: false)

    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
    get history_path
    assert_redirected_to new_user_session_path

    user.update!(active: true)
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
    get history_path
    assert_response :success

    user.update!(active: false)
    get history_path
    assert_redirected_to new_user_session_path
  end

  test "registration does not accept privileged account attributes" do
    email = "new-student@example.test"
    assert_difference("User.count") do
      post user_registration_path, params: {
        user: { name: "Novo aluno", email: email, password: PASSWORD,
                password_confirmation: PASSWORD, terms_accepted: "1",
                role: "admin", paid_access: true, active: false }
      }
    end
    user = User.find_by!(email: email)
    assert_predicate user, :student?
    assert_not user.paid_access?
    assert_predicate user, :active?
  end

  test "sign in sends a content security policy and disables caching" do
    get new_user_session_path
    assert_response :success
    assert_includes response.headers.fetch("Content-Security-Policy"), "frame-ancestors 'none'"
    assert_includes response.headers.fetch("Content-Security-Policy"), "form-action 'self'"
    assert_includes response.headers.fetch("Cache-Control"), "no-store"
  end
end
