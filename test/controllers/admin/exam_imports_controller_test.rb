require "test_helper"

class Admin::ExamImportsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @student = User.create!(
      name: "Aluno Teste Importacao",
      email: "student-import-test@example.com",
      password: "TestPassword123!",
      role: :student,
      active: true
    )

    @admin = User.create!(
      name: "Admin Teste Importacao",
      email: "admin-import-test@example.com",
      password: "TestPassword123!",
      role: :admin,
      active: true
    )
  end

  test "anonymous cannot access import history" do
    get admin_exam_imports_path
    assert_redirected_to new_user_session_path
  end

  test "anonymous cannot access import form" do
    get new_admin_exam_import_path
    assert_redirected_to new_user_session_path
  end

  test "anonymous cannot access import details" do
    get admin_exam_import_path(0)
    assert_redirected_to new_user_session_path
  end

  test "anonymous cannot create imports" do
    assert_no_difference "ExamImport.count" do
      post admin_exam_imports_path, params: {
        exam_import: { classification_method: "ai" }
      }
    end

    assert_redirected_to new_user_session_path
  end

  test "student cannot access import history" do
    sign_in @student

    get admin_exam_imports_path
    assert_redirected_to root_path
  end

  test "student cannot access import form" do
    sign_in @student

    get new_admin_exam_import_path
    assert_redirected_to root_path
  end

  test "student cannot access import details" do
    sign_in @student

    get admin_exam_import_path(0)
    assert_redirected_to root_path
  end

  test "student cannot create imports" do
    sign_in @student

    assert_no_difference "ExamImport.count" do
      post admin_exam_imports_path, params: {
        exam_import: { classification_method: "ai" }
      }
    end

    assert_redirected_to root_path
  end

  test "admin can access history and import form" do
    sign_in @admin

    get admin_exam_imports_path
    assert_response :success

    get new_admin_exam_import_path
    assert_response :success
  end
end