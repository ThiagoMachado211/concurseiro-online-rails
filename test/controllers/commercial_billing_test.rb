require 'test_helper'
require 'minitest/mock'
require 'ostruct'

class CommercialBillingTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  ENV_KEYS = %w[STRIPE_SECRET_KEY STRIPE_PRICE_ID STRIPE_WEBHOOK_SECRET
                STRIPE_ENABLED STRIPE_LIVE_ENABLED APP_BASE_URL APP_HOST].freeze

  setup do
    @old_env = ENV_KEYS.to_h { |key| [key, ENV[key]] }
    ENV.update(
      'STRIPE_SECRET_KEY' => 'sk_test_release_mock',
      'STRIPE_PRICE_ID' => 'price_mock',
      'STRIPE_WEBHOOK_SECRET' => 'whsec_release_mock',
      'STRIPE_ENABLED' => 'true',
      'STRIPE_LIVE_ENABLED' => 'false',
      'APP_BASE_URL' => 'http://127.0.0.1:3001',
      'APP_HOST' => 'www.example.test'
    )
    @student = User.create!(name: 'Aluno de homologacao', email: 'billing-release@example.test',
      password: 'Password123!', active: true, paid_access: false)
  end

  teardown do
    @old_env.each { |key, value| ENV[key] = value }
  end

  test 'sandbox mode only in local environments and production requires live opt in' do
    assert_equal :test, StripeBilling.api_mode
    assert StripeBilling.enabled?
    Rails.stub(:env, ActiveSupport::StringInquirer.new('production')) do
      ENV['APP_BASE_URL'] = 'https://www.example.test'
      ENV['STRIPE_LIVE_ENABLED'] = 'true'
      refute StripeBilling.enabled?
      refute StripeBilling.webhook_ready?
      ENV['STRIPE_SECRET_KEY'] = 'sk_live_release_mock'
      ENV['STRIPE_LIVE_ENABLED'] = 'false'
      refute StripeBilling.enabled?
      assert_raises(StripeBilling::Error) { StripeBilling.options }
      ENV['STRIPE_LIVE_ENABLED'] = 'true'
      CommercialPolicy.stub(:registration_open?, true) do
        assert StripeBilling.enabled?
        assert_equal :live, StripeBilling.api_mode
        ENV['APP_BASE_URL'] = 'https://another.example.test'
        refute StripeBilling.enabled?
        ENV['APP_BASE_URL'] = 'http://www.example.test'
        refute StripeBilling.enabled?
      end
    end
    assert_nil StripeBilling.api_mode
    refute StripeBilling.webhook_ready?
    assert_raises(StripeBilling::Error) { StripeBilling.options }
  end

  test 'unsafe return URL and inconsistent configuration fail closed' do
    %w[http://example.test https://user@example.test https://example.test/path
       https://example.test?next=1 https://example.test/#fragment].each do |url|
      ENV['APP_BASE_URL'] = url
      refute StripeBilling.enabled?, url
    end
    ENV['APP_BASE_URL'] = 'http://localhost:3001'
    ENV.delete('STRIPE_PRICE_ID')
    refute StripeBilling.enabled?
  end

  test 'unauthenticated visitor cannot initiate checkout or portal' do
    post subscription_path
    assert_redirected_to new_user_session_url
    post portal_subscription_path
    assert_redirected_to new_user_session_url
  end

  test 'disabled checkout cannot create a membership even via direct POST' do
    ENV['STRIPE_ENABLED'] = 'false'
    sign_in @student
    get subscription_path
    assert_response :success
    assert_select 'form[action=?]', subscription_path, count: 0
    assert_select 'p', text: /Contratação temporariamente indisponível/
    assert_no_difference 'StripeMembership.count' do
      post subscription_path
      assert_redirected_to subscription_path
    end
  end

  test 'sandbox has explicit notice and checkout alone leaves free access' do
    sign_in @student
    get subscription_path
    assert_response :success
    assert_select 'p', text: /Ambiente de teste Stripe/
    assert_select 'button', text: 'Assinar Premium'
    StripeBilling.stub(:checkout, 'https://checkout.stripe.com/test') do
      post subscription_path
    end
    assert_redirected_to 'https://checkout.stripe.com/test'
    refute @student.reload.paid_access?
    assert_equal 10, @student.daily_answer_limit
  end

  test 'pausing new sales preserves management of own subscription' do
    ENV['STRIPE_ENABLED'] = 'false'
    membership = @student.create_stripe_membership!(customer_id: 'cus_own', paid_until: 2.days.from_now)
    sign_in @student
    get subscription_path
    assert_response :success
    assert_select 'button', text: 'Gerenciar assinatura'
    assert_select 'button', text: 'Assinar Premium', count: 0

    creator = ->(params, _options) {
      assert_equal membership.customer_id, params.fetch(:customer)
      assert_equal 'http://127.0.0.1:3001/subscription', params.fetch(:return_url)
      OpenStruct.new(url: 'https://billing.stripe.com/p/session/test')
    }
    Stripe::BillingPortal::Session.stub(:create, creator) do
      post portal_subscription_path, params: {customer_id: 'cus_other'}
    end
    assert_redirected_to 'https://billing.stripe.com/p/session/test'
    assert @student.reload.paid_access?
  end

  test 'unsafe portal destination cannot be returned' do
    membership = @student.create_stripe_membership!(customer_id: 'cus_own')
    Stripe::BillingPortal::Session.stub(:create, OpenStruct.new(url: 'https://bad.example.test/')) do
      assert_raises(StripeBilling::Error) { StripeBilling.portal(membership) }
    end
  end

  test 'paid access expiry restores the free daily limit' do
    membership = @student.create_stripe_membership!(customer_id: 'cus_mock', paid_until: 2.days.from_now)
    assert_nil @student.reload.daily_answer_limit
    membership.update!(paid_until: 1.second.ago)
    assert_equal 10, @student.reload.daily_answer_limit
  end
end
