require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  test "visitor sees the public home and sign-up link" do
    get root_url

    assert_response :success
    assert_select "main a[href=?]", new_user_registration_path, text: "Criar conta"
  end

  test "student sees the study home with their own summary" do
    sign_in users(:one)
    questions(:one).update!(status: :published, correct_answer: "C")

    get root_url

    assert_response :success
    assert_select "h1", text: "Olá, #{users(:one).name}!"
    assert_select "main a[href=?]", questions_path(subject_id: subjects(:one).id)
    assert_select "main a[href=?]", performance_path, count: 0
  end

  test "admin lands on the dashboard with shortcuts for question management" do
    sign_in users(:two)

    get root_url

    assert_redirected_to admin_root_url
    follow_redirect!
    assert_select "h1", text: "Painel administrativo"
    assert_select "main a[href=?]", admin_questions_path(status: "pending_review")
    assert_select "main a[href=?]", new_admin_question_import_path
  end
end
