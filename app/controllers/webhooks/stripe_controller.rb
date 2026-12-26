module Webhooks
  class StripeController < ActionController::Base
    skip_forgery_protection
    def create
      secret = ENV['STRIPE_WEBHOOK_SECRET'].to_s
      return head :service_unavailable if secret.blank?
      event = ::Stripe::Webhook.construct_event(request.raw_post, request.headers['Stripe-Signature'].to_s, secret)
      return head :service_unavailable unless StripeBilling.webhook_ready?
      return head :bad_request unless event.livemode == (StripeBilling.api_mode == :live)
      StripeBilling.event(event)
      head :ok
    rescue ::Stripe::SignatureVerificationError, JSON::ParserError
      head :bad_request
    rescue ::Stripe::StripeError, StripeBilling::Error, ActiveRecord::ActiveRecordError, KeyError
      head :service_unavailable
    end
  end
end
