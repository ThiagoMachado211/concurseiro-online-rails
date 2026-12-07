require 'test_helper'
require 'minitest/mock'
require 'openssl'

class StripeWebhookSecurityTest < ActionDispatch::IntegrationTest
  setup do
    @old_secret = ENV['STRIPE_WEBHOOK_SECRET']
    @old_key = ENV['STRIPE_SECRET_KEY']

    ENV['STRIPE_WEBHOOK_SECRET'] = 'whsec_mock'
    ENV['STRIPE_SECRET_KEY'] = 'sk_test_mock'
  end

  teardown do
    ENV['STRIPE_WEBHOOK_SECRET'] = @old_secret
    ENV['STRIPE_SECRET_KEY'] = @old_key
  end

  def send_event(livemode: false, valid: true)
    payload = {
      id: 'evt_mock',
      object: 'event',
      type: 'invoice.paid',
      livemode: livemode,
      data: {
        object: { id: 'in_mock' }
      }
    }.to_json

    timestamp = Time.now.to_i

    signature = OpenSSL::HMAC.hexdigest(
      'SHA256',
      valid ? 'whsec_mock' : 'wrong_secret',
      "#{timestamp}.#{payload}"
    )

    post '/webhooks/stripe',
      params: payload,
      headers: {
        'CONTENT_TYPE' => 'application/json',
        'Stripe-Signature' =>
          "t=#{timestamp},v1=#{signature}"
      }
  end

  test 'invalid signature is rejected' do
    send_event(valid: false)
    assert_response :bad_request
  end

  test 'production event rejected in test mode' do
    send_event(livemode: true)
    assert_response :bad_request
  end

  test 'valid test event is accepted' do
    called = false

    StripeBilling.stub(:event, ->(_event) { called = true }) do
      send_event
    end

    assert_response :ok
    assert called
  end

  test 'processing failure returns retryable response' do
    handler = ->(_event) {
      raise StripeBilling::Error, 'Temporary failure'
    }

    StripeBilling.stub(:event, handler) do
      send_event
    end

    assert_response :service_unavailable
  end
end
