require 'test_helper'
require 'minitest/mock'

class SubscriptionSyncTest < ActiveSupport::TestCase
  setup do
    @user = User.create!(name: 'Teste Financeiro', email: 'financeiro@example.test', password: 'Password123!', active: true, paid_access: false)
    @subscription = @user.create_subscription!(external_reference: 'test-reference', provider_id: 'test-subscription', status: 'authorized')
    @payment = { 'id' => 123, 'status' => 'approved', 'currency_id' => 'BRL', 'transaction_amount' => 19.99, 'transaction_amount_refunded' => 0, 'date_approved' => Time.current.iso8601 }
    @invoice = { 'preapproval_id' => 'test-subscription', 'status' => 'processed', 'payment' => { 'id' => 123 } }
  end

  def sync
    fake = ->(method, path) do
      assert_equal :get, method
      case path
      when '/authorized_payments/456' then @invoice
      when '/v1/payments/123' then @payment
      else flunk "Unexpected API path: #{path}"
      end
    end
    MercadoPagoClient.stub(:request, fake) { SubscriptionSync.invoice('456') }
    @user.reload
    @subscription.reload
  end

  test 'authorization alone does not grant access' do
    refute @user.paid_access?
  end

  test 'approved payment grants access and repeated event does not extend it' do
    sync
    assert @user.paid_access?
    expiry = @subscription.paid_until
    sync
    assert_equal expiry, @subscription.paid_until
    assert_equal 1, @subscription.subscription_payments.count
  end

  test 'rejected payment does not grant access' do
    @payment['status'] = 'rejected'
    sync
    refute @user.paid_access?
  end

  test 'incorrect amount does not grant access' do
    @payment['transaction_amount'] = 1
    sync
    refute @user.paid_access?
  end

  test 'refund revokes access when invoice is reconciled again' do
    sync
    @payment['status'] = 'refunded'
    @payment['transaction_amount_refunded'] = 19.99
    sync
    refute @user.paid_access?
  end

  test 'expired subscription does not grant access but manual grant survives' do
    @subscription.update!(paid_until: 1.day.ago)
    refute @user.reload.paid_access?
    @user.update!(paid_access: true)
    assert @user.reload.paid_access?
  end

  test 'cancellation preserves already paid period' do
    sync
    @subscription.update!(status: 'cancelled')
    assert @user.reload.paid_access?
  end
end
