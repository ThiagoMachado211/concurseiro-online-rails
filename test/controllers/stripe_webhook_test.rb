require 'test_helper'
require 'minitest/mock'
class StripeWebhookTest < ActionDispatch::IntegrationTest
  test 'unsigned webhook rejected' do
    old = ENV['STRIPE_WEBHOOK_SECRET']
    ENV['STRIPE_WEBHOOK_SECRET'] = 'whsec_test'
    post '/webhooks/stripe', params: '{}', headers: {'CONTENT_TYPE' => 'application/json'}
    assert_response :bad_request
  ensure
    ENV['STRIPE_WEBHOOK_SECRET'] = old
  end
end
