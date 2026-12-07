require 'test_helper'
require 'minitest/mock'
class StripeBillingTest < ActiveSupport::TestCase
  setup do
    @user = User.create!(name: 'Stripe Teste', email: 'stripe@example.test', password: 'Password123!', active: true, paid_access: false)
    @membership = @user.create_stripe_membership!(customer_id: 'cus_test')
  end
  test 'checkout alone does not grant access' do
    @membership.update!(checkout_id: 'cs_test', subscription_id: 'sub_test')
    refute @user.reload.paid_access?
  end
  test 'paid period grants access and expiry removes it' do
    @membership.update!(paid_until: 1.day.from_now)
    assert @user.reload.paid_access?
    @membership.update!(paid_until: 1.day.ago)
    refute @user.reload.paid_access?
  end
  test 'manual access survives expired stripe membership' do
    @user.update!(paid_access: true)
    @membership.update!(paid_until: 1.day.ago)
    assert @user.reload.paid_access?
  end
  test 'pending mercado pago does not prevent stripe membership' do
    @user.create_subscription!(external_reference: SecureRandom.uuid, status: 'creating')
    assert @user.reload.stripe_membership.present?
    refute @user.paid_access?
  end
end
