module Webhooks
  class StripeController < ActionController::Base
    skip_forgery_protection
    def create
      secret = ENV['STRIPE_WEBHOOK_SECRET'].to_s
      return head :service_unavailable if secret.blank?
      event = ::Stripe::Webhook.construct_event(request.raw_post, request.headers['Stripe-Signature'].to_s, secret)
      key = ENV.fetch('STRIPE_SECRET_KEY')
      return head :bad_request unless event.livemode == key.start_with?('sk_live_')
      StripeBilling.event(event)
      head :ok
    rescue ::Stripe::SignatureVerificationError, JSON::ParserError
      head :bad_request
    rescue ::Stripe::StripeError, StripeBilling::Error, ActiveRecord::ActiveRecordError, KeyError
      head :service_unavailable
    end
  end
end
