require 'test_helper'
require 'minitest/mock'
require 'openssl'

class MercadoPagoWebhookTest < ActionDispatch::IntegrationTest
  setup do
    @previous_secret = ENV['MERCADO_PAGO_WEBHOOK_SECRET']
    ENV['MERCADO_PAGO_WEBHOOK_SECRET'] = 'local-test-secret'
  end

  teardown do
    ENV['MERCADO_PAGO_WEBHOOK_SECRET'] = @previous_secret
  end

  test 'unsigned notification is rejected' do
    post '/webhooks/mercado_pago?data.id=456&type=subscription_authorized_payment'
    assert_response :unauthorized
  end

  test 'signed notification calls invoice reconciliation' do
    ts = Time.now.to_i.to_s
    signature = OpenSSL::HMAC.hexdigest('SHA256', 'local-test-secret', "id:456;request-id:test-request;ts:#{ts};")
    called = false
    SubscriptionSync.stub(:invoice, ->(id) { assert_equal '456', id; called = true }) do
      post '/webhooks/mercado_pago?data.id=456&type=subscription_authorized_payment', headers: { 'X-Request-Id' => 'test-request', 'X-Signature' => "ts=#{ts},v1=#{signature}" }
    end
    assert_response :success
    assert called
  end
end
