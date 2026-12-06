require 'openssl'
module Webhooks
  class MercadoPagoController < ActionController::Base
    skip_forgery_protection
    def create
      secret = ENV['MERCADO_PAGO_WEBHOOK_SECRET'].to_s
      id = request.query_parameters['data.id'].to_s.downcase
      rid = request.headers['x-request-id'].to_s
      parts = request.headers['x-signature'].to_s.split(',').map { |p| p.strip.split('=', 2) }.to_h
      ts = parts['ts'].to_s
      signature = parts['v1'].to_s
      return head :unauthorized if secret.empty? || id.empty? || rid.empty? || !ts.match?(/\A\d+\z/) || !signature.match?(/\A[0-9a-f]{64}\z/)
      expected = OpenSSL::HMAC.hexdigest('SHA256', secret, "id:#{id};request-id:#{rid};ts:#{ts};")
      return head :unauthorized unless ActiveSupport::SecurityUtils.secure_compare(expected, signature)
      case params[:type]
      when 'subscription_authorized_payment'
        SubscriptionSync.invoice(id)
      when 'subscription_preapproval'
        s = Subscription.find_by(provider_id: id)
        SubscriptionSync.call(s) if s
      end
      head :ok
    rescue MercadoPagoClient::Error, ActiveRecord::ActiveRecordError, KeyError, ArgumentError
      head :service_unavailable
    end
  end
end
