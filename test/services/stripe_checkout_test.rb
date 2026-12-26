require 'test_helper'
require 'minitest/mock'
require 'ostruct'

class StripeCheckoutTest < ActiveSupport::TestCase
  setup do
    @previous_env = ENV.to_h.slice(
      'STRIPE_SECRET_KEY',
      'STRIPE_PRICE_ID',
      'APP_BASE_URL',
      'STRIPE_ENABLED',
      'STRIPE_WEBHOOK_SECRET'
    )

    ENV['STRIPE_SECRET_KEY'] = 'sk_test_release_mock'
    ENV['STRIPE_PRICE_ID'] = 'price_mock'
    ENV['APP_BASE_URL'] = 'http://localhost:3000'
    ENV['STRIPE_ENABLED'] = 'true'
    ENV['STRIPE_WEBHOOK_SECRET'] = 'whsec_release_mock'

    @user = User.create!(
      name: 'Checkout Teste',
      email: 'checkout@example.test',
      password: 'Password123!',
      active: true,
      paid_access: false
    )

    @membership = @user.create_stripe_membership!(
      customer_id: 'cus_checkout'
    )

    @price = OpenStruct.new(
      active: true,
      currency: 'brl',
      unit_amount: 1999,
      type: 'recurring',
      billing_scheme: 'per_unit',
      recurring: OpenStruct.new(
        interval: 'month',
        interval_count: 1,
        usage_type: 'licensed',
        trial_period_days: nil
      )
    )

    @session = OpenStruct.new(
      id: 'cs_checkout',
      status: 'open',
      url: 'https://checkout.stripe.com/test',
      subscription: nil
    )
  end

  teardown do
    %w[
      STRIPE_SECRET_KEY
      STRIPE_PRICE_ID
      APP_BASE_URL
      STRIPE_ENABLED
      STRIPE_WEBHOOK_SECRET
    ].each do |key|
      ENV[key] = @previous_env[key]
    end
  end

  test 'repeated checkout reuses existing session' do
    calls = 0

    creator = lambda do |*args|
      calls += 1
      @session
    end

    Stripe::Price.stub(:retrieve, @price) do
      Stripe::Checkout::Session.stub(:create, creator) do
        Stripe::Checkout::Session.stub(:retrieve, @session) do
          first = StripeBilling.checkout(@user)
          second = StripeBilling.checkout(@user)

          assert_equal first, second
          assert_equal 1, calls
          assert_equal 'cs_checkout',
                       @membership.reload.checkout_id
        end
      end
    end
  end

  test 'active subscription prevents new checkout' do
    @membership.update!(
      subscription_id: 'sub_active'
    )

    subscription = OpenStruct.new(status: 'active')

    Stripe::Subscription.stub(:retrieve, subscription) do
      assert_raises(StripeBilling::Error) do
        StripeBilling.checkout(@user)
      end
    end
  end

  test 'completed checkout with active subscription is blocked' do
    @membership.update!(
      checkout_id: 'cs_previous'
    )

    session = OpenStruct.new(
      status: 'complete',
      subscription: 'sub_active'
    )

    subscription = OpenStruct.new(status: 'active')

    Stripe::Checkout::Session.stub(:retrieve, session) do
      Stripe::Subscription.stub(:retrieve, subscription) do
        assert_raises(StripeBilling::Error) do
          StripeBilling.checkout(@user)
        end
      end
    end
  end

  test 'expired checkout permits new session' do
    @membership.update!(
      checkout_id: 'cs_expired',
      attempt_key: 'old_key',
      attempt_started_at: 1.hour.ago
    )

    expired = OpenStruct.new(status: 'expired')

    Stripe::Checkout::Session.stub(:retrieve, expired) do
      Stripe::Price.stub(:retrieve, @price) do
        Stripe::Checkout::Session.stub(:create, @session) do
          StripeBilling.checkout(@user)
        end
      end
    end

    @membership.reload

    assert_equal 'cs_checkout', @membership.checkout_id
    refute_equal 'old_key', @membership.attempt_key
  end

  test 'failed request preserves idempotency key' do
    keys = []

    creator = lambda do |params, options|
      keys << options[:idempotency_key]

      if keys.length == 1
        raise StripeBilling::Error, 'Temporary failure'
      end

      @session
    end

    Stripe::Price.stub(:retrieve, @price) do
      Stripe::Checkout::Session.stub(:create, creator) do
        assert_raises(StripeBilling::Error) do
          StripeBilling.checkout(@user)
        end

        assert @membership.reload.attempt_key.present?

        StripeBilling.checkout(@user)
      end
    end

    assert_equal 2, keys.length
    assert_equal keys.first, keys.last
  end

  test 'incorrect price prevents checkout' do
    @price.unit_amount = 999

    Stripe::Price.stub(:retrieve, @price) do
      assert_raises(StripeBilling::Error) do
        StripeBilling.checkout(@user)
      end
    end

    assert_nil @membership.reload.checkout_id
  end

  test 'checkout cannot run when new sales are paused' do
    ENV['STRIPE_ENABLED'] = 'false'
    assert_raises(StripeBilling::Error) { StripeBilling.checkout(@user) }
    assert_nil @membership.reload.checkout_id
  end

  test 'metered price is rejected' do
    @price.recurring.usage_type = 'metered'
    Stripe::Price.stub(:retrieve, @price) do
      assert_raises(StripeBilling::Error) { StripeBilling.checkout(@user) }
    end
    assert_nil @membership.reload.checkout_id
  end

  test 'price with trial is rejected' do
    @price.recurring.trial_period_days = 7
    Stripe::Price.stub(:retrieve, @price) do
      assert_raises(StripeBilling::Error) { StripeBilling.checkout(@user) }
    end
  end

  test 'paid user cannot create another checkout' do
    @user.update!(paid_access: true)
    assert_raises(StripeBilling::Error) { StripeBilling.checkout(@user) }
    assert_nil @membership.reload.checkout_id
  end

  test 'existing session destination must be Stripe HTTPS' do
    @membership.update!(checkout_id: 'cs_checkout')
    @session.url = 'https://checkout.stripe.com.example.test/checkout'
    Stripe::Checkout::Session.stub(:retrieve, @session) do
      assert_raises(StripeBilling::Error) { StripeBilling.checkout(@user) }
    end
  end

  test 'old unresolved attempt is blocked' do
    @membership.update!(
      attempt_key: 'old_attempt',
      attempt_started_at: 24.hours.ago
    )

    assert_raises(StripeBilling::Error) do
      StripeBilling.checkout(@user)
    end
  end
end
