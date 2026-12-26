require 'test_helper'
require 'minitest/mock'
require 'ostruct'

class StripeFinancialTest < ActiveSupport::TestCase
  setup do
    @old_key = ENV['STRIPE_SECRET_KEY']
    @old_price = ENV['STRIPE_PRICE_ID']

    ENV['STRIPE_SECRET_KEY'] = 'sk_test_release_mock'
    ENV['STRIPE_PRICE_ID'] = 'price_mock'

    @user = User.create!(
      name: 'Teste Financeiro',
      email: 'financial@example.test',
      password: 'Password123!',
      active: true,
      paid_access: false
    )

    @membership = @user.create_stripe_membership!(
      customer_id: 'cus_mock',
      subscription_id: 'sub_mock'
    )

    @subscription = OpenStruct.new(
      id: 'sub_mock',
      customer: 'cus_mock',
      metadata: {
        'membership_id' => @membership.id.to_s
      }
    )
  end

  teardown do
    ENV['STRIPE_SECRET_KEY'] = @old_key
    ENV['STRIPE_PRICE_ID'] = @old_price
  end

  def process_invoice(
    id: 'in_mock',
    status: 'paid',
    amount: 1999,
    currency: 'brl',
    refunded: 0,
    disputed: false,
    price: 'price_mock',
    captured: true,
    amount_captured: amount,
    charge_customer: 'cus_mock',
    charge_invoice: id,
    period_end: 30.days.from_now
  )
    line = OpenStruct.new(
      price: OpenStruct.new(id: price),
      quantity: 1,
      proration: false,
      period: OpenStruct.new(end: period_end.to_i)
    )

    invoice = OpenStruct.new(
      id: id,
      customer: 'cus_mock',
      subscription: 'sub_mock',
      status: status,
      currency: currency,
      amount_paid: amount,
      charge: "ch_#{id}",
      lines: OpenStruct.new(data: [line])
    )

    charge = OpenStruct.new(
      paid: status == 'paid',
      captured: captured,
      currency: currency,
      amount: amount,
      amount_captured: amount_captured,
      customer: charge_customer,
      invoice: charge_invoice,
      amount_refunded: refunded,
      disputed: disputed
    )

    Stripe::Invoice.stub(:retrieve, invoice) do
      Stripe::Subscription.stub(:retrieve, @subscription) do
        Stripe::Charge.stub(:retrieve, charge) do
          StripeBilling.invoice(id)
        end
      end
    end

    @membership.reload
    @user.reload
  end

  test 'approved invoice grants premium' do
    process_invoice
    assert @user.paid_access?
    assert_equal 1, @membership.stripe_receipts.count
  end

  test 'approved renewal extends paid period' do
    process_invoice(
      id: 'in_first',
      period_end: 30.days.from_now
    )

    previous = @membership.paid_until

    process_invoice(
      id: 'in_renewal',
      period_end: 60.days.from_now
    )

    assert_operator @membership.paid_until, :>, previous
    assert_equal 2, @membership.stripe_receipts.count
  end

  test 'failed renewal preserves previous paid period' do
    process_invoice(id: 'in_first')
    previous = @membership.paid_until

    process_invoice(
      id: 'in_failed',
      status: 'open',
      amount: 0,
      period_end: 60.days.from_now
    )

    assert_equal previous, @membership.paid_until
    assert @user.paid_access?
  end

  test 'failed first payment does not grant premium' do
    process_invoice(status: 'open', amount: 0)

    refute @user.paid_access?
    assert_nil @membership.paid_until
  end

  test 'duplicate invoice is idempotent' do
    expiration = 30.days.from_now

    2.times do
      process_invoice(period_end: expiration)
    end

    assert_equal 1, @membership.stripe_receipts.count
    assert_equal expiration.to_i,
                 @membership.paid_until.to_i
  end

  test 'full refund revokes premium' do
    process_invoice
    assert @user.paid_access?

    process_invoice(refunded: 1999)

    refute @user.paid_access?
    assert_nil @membership.paid_until
  end

  test 'partial refund invalidates receipt' do
    process_invoice
    process_invoice(refunded: 500)

    refute @user.paid_access?
  end

  test 'disputed charge revokes premium' do
    process_invoice
    process_invoice(disputed: true)

    refute @user.paid_access?
  end

  test 'resolved dispute restores eligible access' do
    process_invoice
    process_invoice(disputed: true)

    refute @user.paid_access?

    process_invoice(disputed: false)

    assert @user.paid_access?
  end

  test 'uncaptured charge does not grant premium' do
    process_invoice(captured: false, amount_captured: 0)
    refute @user.paid_access?
  end

  test 'partial capture does not grant premium' do
    process_invoice(amount_captured: 1500)
    refute @user.paid_access?
  end

  test 'charge for another customer does not grant premium' do
    process_invoice(charge_customer: 'cus_other')
    refute @user.paid_access?
  end

  test 'charge for another invoice does not grant premium' do
    process_invoice(charge_invoice: 'in_other')
    refute @user.paid_access?
  end

  test 'incorrect amount does not grant premium' do
    process_invoice(amount: 999)

    refute @user.paid_access?
  end

  test 'incorrect currency does not grant premium' do
    process_invoice(currency: 'usd')

    refute @user.paid_access?
  end

  test 'incorrect price does not grant premium' do
    process_invoice(price: 'price_wrong')

    refute @user.paid_access?
  end

  test 'refund preserves manual premium access' do
    @user.update!(paid_access: true)

    process_invoice
    process_invoice(refunded: 1999)

    assert @user.paid_access?
  end

  test 'refunded renewal preserves earlier eligible period' do
    process_invoice(
      id: 'in_first',
      period_end: 30.days.from_now
    )

    previous = @membership.paid_until

    process_invoice(
      id: 'in_second',
      period_end: 60.days.from_now
    )

    process_invoice(
      id: 'in_second',
      refunded: 1999
    )

    assert_equal previous, @membership.paid_until
  end
end
