require "test_helper"
require "minitest/mock"

class CommercialReadinessTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  ENV_KEYS = (CommercialPolicy::REQUIRED_PUBLIC + CommercialPolicy::SMTP_KEYS +
    %w[COMMERCIAL_LEGAL_READY COMMERCIAL_PRIVACY_EMAIL COMMERCIAL_MAIL_VALIDATED SMTP_PORT]).freeze

  setup do
    @old_env = ENV_KEYS.to_h { |key| [key, ENV[key]] }
    ENV_KEYS.each { |key| ENV.delete(key) }
  end

  teardown do
    @old_env.each { |key, value| ENV[key] = value }
  end

  test "commercial pages are accessible to guests without disclosing unapproved information" do
    ENV["COMMERCIAL_OPERATOR_NAME"] = "Unapproved private identity"
    [terms_path, privacy_path, support_path].each do |url|
      get url
      assert_response :success
      assert_includes response.body, "Informações comerciais em preparação"
      refute_includes response.body, "Unapproved private identity"
    end
    get root_path
    assert_select "footer a[href=?]", terms_path
    assert_select "footer a[href=?]", privacy_path
    assert_select "footer a[href=?]", support_path
  end

  test "production cannot open registration before identity review and mail validation" do
    Rails.stub(:env, ActiveSupport::StringInquirer.new("production")) do
      refute CommercialPolicy.registration_open?
      ENV.update(
        "COMMERCIAL_OPERATOR_TYPE" => "pj",
        "COMMERCIAL_OPERATOR_NAME" => "Empresa fictícia de teste",
        "COMMERCIAL_OPERATOR_DOCUMENT" => "00.000.000/0000-00",
        "COMMERCIAL_OPERATOR_ADDRESS" => "Endereço fictício",
        "COMMERCIAL_SUPPORT_EMAIL" => "support@example.test",
        "COMMERCIAL_LEGAL_UPDATED_ON" => Date.current.iso8601,
        "COMMERCIAL_RETENTION_NOTICE" => "Texto fictício",
        "COMMERCIAL_TRANSFER_NOTICE" => "Texto fictício",
        "COMMERCIAL_LEGAL_READY" => "true"
      )
      assert CommercialPolicy.approved?
      refute CommercialPolicy.registration_open?
      ENV.update("SMTP_HOST" => "smtp.example.test", "SMTP_USERNAME" => "mock",
        "SMTP_PASSWORD" => "not-a-real-secret", "SMTP_FROM" => "sender@example.test")
      refute CommercialPolicy.registration_open?
      ENV["COMMERCIAL_MAIL_VALIDATED"] = "true"
      assert CommercialPolicy.registration_open?
      ENV["COMMERCIAL_LEGAL_READY"] = "false"
      refute CommercialPolicy.registration_open?
      assert_empty CommercialPolicy.public_details
    end
  end

  test "new checkout cannot bypass commercial readiness but portal and webhook remain independent" do
    old = ENV["STRIPE_ENABLED"]
    ENV["STRIPE_ENABLED"] = "true"
    StripeBilling.stub(:portal_enabled?, true) do
      CommercialPolicy.stub(:registration_open?, false) do
        refute StripeBilling.enabled?
        assert StripeBilling.portal_enabled?
      end
    end
  ensure
    ENV["STRIPE_ENABLED"] = old
  end

  test "signup requires acceptance of terms and remains blocked by readiness gate" do
    get new_user_registration_path
    assert_response :success
    assert_select "input[name='user[terms_accepted]'][required]"
    attributes = {name: "Teste Termos", email: "terms-test@example.test",
      password: "Password12345!", password_confirmation: "Password12345!"}
    assert_no_difference "User.count" do
      post user_registration_path, params: {user: attributes}
      assert_redirected_to new_user_registration_path
      CommercialPolicy.stub(:registration_open?, false) do
        post user_registration_path, params: {user: attributes.merge(terms_accepted: "1")}
        assert_redirected_to new_user_registration_path
      end
    end
  end

  test "stripe linked account cannot be deleted directly" do
    user = User.create!(name: "Aluno teste", email: "billing-delete@example.test",
      password: "Password12345!", active: true, paid_access: false)
    membership = user.create_stripe_membership!(customer_id: "cus_delete_mock")
    sign_in user
    get edit_user_registration_path
    assert_response :success
    assert_select "a[href=?]", support_path
    assert_no_difference "User.count" do
      delete user_registration_path
      assert_redirected_to support_path
    end
    assert StripeMembership.exists?(membership.id)
  end

  test "admin account cannot be deleted via self service" do
    user = users(:two)
    assert user.admin?
    sign_in user
    assert_no_difference "User.count" do
      delete user_registration_path
      assert_redirected_to support_path
    end
  end

  test "ordinary free account without billing can still be deleted" do
    user = User.create!(name: "Aluno teste", email: "free-delete@example.test",
      password: "Password12345!", active: true, paid_access: false)
    sign_in user
    assert_no_difference "User.count" do
      delete user_registration_path, params: {confirm_account_deletion: "1", current_password: "wrong"}
      assert_redirected_to edit_user_registration_path
      delete user_registration_path, params: {current_password: "Password12345!"}
      assert_redirected_to edit_user_registration_path
    end
    assert_difference "User.count", -1 do
      delete user_registration_path, params: {confirm_account_deletion: "1", current_password: "Password12345!"}
    end
    refute User.exists?(user.id)
  end

  test "guest and student cannot access exam document administration" do
    get admin_exam_imports_path
    assert_redirected_to new_user_session_path
    sign_in users(:one)
    get admin_exam_imports_path
    assert_redirected_to root_path
    get admin_exam_import_path(123456)
    assert_redirected_to root_path
  end

  test "default Active Storage download routes are not exposed" do
    assert_equal false, Rails.application.config.active_storage.draw_routes
    assert_raises(ActionController::RoutingError) do
      Rails.application.routes.recognize_path("/rails/active_storage/blobs/redirect/fake/document.pdf", method: :get)
    end
  end
end
