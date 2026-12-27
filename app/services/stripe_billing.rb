require 'uri'

class StripeBilling
  class Error < StandardError; end
  VERSION = '2024-06-20'

  # Production never accepts sandbox payments. Local environments never use
  # live keys. Production live access requires an independent explicit opt-in.
  def self.api_mode
    key = ENV['STRIPE_SECRET_KEY'].to_s
    if Rails.env.production?
      return :live if ENV['STRIPE_LIVE_ENABLED'] == 'true' && key.match?(/\A(?:sk|rk)_live_[A-Za-z0-9_]+\z/)
    elsif Rails.env.test? || Rails.env.development?
      return :test if key.match?(/\A(?:sk|rk)_test_[A-Za-z0-9_]+\z/)
    end
    nil
  end

  def self.webhook_ready?
    api_mode.present? &&
      ENV['STRIPE_WEBHOOK_SECRET'].to_s.match?(/\Awhsec_[A-Za-z0-9_]+\z/) &&
      ENV['STRIPE_PRICE_ID'].to_s.match?(/\Aprice_[A-Za-z0-9_]+\z/)
  end

  # The sales switch controls new signups, not management or payment events
  # of existing subscribers. Keep the live opt-in and keys configured when
  # pausing new sales so that renewals, refunds and cancellation still work.
  def self.enabled?
    ENV['STRIPE_ENABLED'] == 'true' && portal_enabled? && CommercialPolicy.registration_open?
  end

  def self.portal_enabled?
    webhook_ready? && valid_base_url?
  end

  def self.valid_base_url?
    uri = URI.parse(ENV['APP_BASE_URL'].to_s)
    return false unless uri.is_a?(URI::HTTP) && uri.host.present?
    return false unless uri.userinfo.nil? && uri.query.nil? && uri.fragment.nil? &&
      ['', '/'].include?(uri.path)

    if Rails.env.production?
      uri.is_a?(URI::HTTPS) && uri.port == 443 &&
        ENV['APP_HOST'].present? && uri.host.casecmp?(ENV['APP_HOST'])
    else
      uri.is_a?(URI::HTTPS) || %w[localhost 127.0.0.1 ::1].include?(uri.hostname)
    end
  rescue URI::InvalidURIError, ArgumentError
    false
  end

  def self.options
    raise Error, 'Ambiente Stripe não autorizado.' unless api_mode
    { api_key: ENV.fetch('STRIPE_SECRET_KEY'), stripe_version: VERSION }
  end

  def self.price_id
    ENV.fetch('STRIPE_PRICE_ID')
  end

  def self.base_url
    raise Error, 'URL de retorno inválida.' unless valid_base_url?
    ENV.fetch('APP_BASE_URL').delete_suffix('/')
  end

  # The initial commercial release uses the default Stripe-hosted pages.
  def self.trusted_url!(value, expected_host)
    uri = URI.parse(value.to_s)
    unless uri.is_a?(URI::HTTPS) && uri.host == expected_host &&
           uri.port == 443 && uri.userinfo.nil?
      raise Error, 'Destino Stripe inválido.'
    end
    value
  rescue URI::InvalidURIError, ArgumentError
    raise Error, 'Destino Stripe inválido.'
  end

  def self.checkout(user)
    raise Error, 'Contratação indisponível.' unless enabled?
    membership = user.with_lock do
      user.reload
      raise Error, 'Acesso pago já ativo.' if user.paid_access?
      raise Error, 'Conta inativa.' unless user.active?
      user.stripe_membership || user.create_stripe_membership!
    end

    membership.with_lock do
      if membership.attempt_key.blank?
        membership.update!(
          attempt_key: SecureRandom.uuid,
          attempt_started_at: Time.current
        )
      end
    end

    membership.with_lock do
      if membership.subscription_id.present?
        sub = Stripe::Subscription.retrieve(
          membership.subscription_id, options
        )

        unless %w[canceled incomplete_expired].include?(sub.status)
          raise Error, 'Use o portal para gerenciar sua assinatura.'
        end
      end

      if membership.checkout_id.present?
        session = Stripe::Checkout::Session.retrieve(
          membership.checkout_id, options
        )

        return trusted_url!(session.url, 'checkout.stripe.com') if session.status == 'open'

        if session.status == 'complete'
          if session.subscription.blank?
            raise Error, 'Pagamento em processamento.'
          end

          previous_sub = Stripe::Subscription.retrieve(
            session.subscription, options
          )

          unless %w[canceled incomplete_expired].include?(previous_sub.status)
            raise Error, 'Use o portal para gerenciar sua assinatura.'
          end
        elsif session.status != 'expired'
          raise Error, 'Contratacao em processamento.'
        end

        membership.update!(
          checkout_id: nil,
          attempt_key: SecureRandom.uuid,
          attempt_started_at: Time.current
        )
      end

      if membership.attempt_started_at.blank? ||
         membership.attempt_started_at < 23.hours.ago
        raise Error, 'Tentativa antiga: contate o suporte.'
      end
    end

    membership.with_lock do
      if membership.subscription_id.present?
        sub = Stripe::Subscription.retrieve(
          membership.subscription_id, options
        )

        unless %w[canceled incomplete_expired].include?(sub.status)
          raise Error, 'Use o portal para gerenciar sua assinatura.'
        end
      end

      if membership.checkout_id.present?
        session = Stripe::Checkout::Session.retrieve(
          membership.checkout_id, options
        )

        return trusted_url!(session.url, 'checkout.stripe.com') if session.status == 'open'

        raise Error, 'Contratacao ja iniciada.'
      end

      if membership.attempt_started_at.blank? ||
         membership.attempt_started_at < 23.hours.ago
        raise Error, 'Tentativa antiga: contate o suporte.'
      end

      if membership.customer_id.blank?
        customer = Stripe::Customer.create(
          {
            email: user.email,
            metadata: {
              membership_id: membership.id.to_s
            }
          },
          options.merge(
            idempotency_key: "customer-#{membership.attempt_key}"
          )
        )

        membership.update!(customer_id: customer.id)
      end

      price = Stripe::Price.retrieve(price_id, options)

      unless price.active &&
             price.currency == 'brl' &&
             price.unit_amount == 1999 &&
             price.type == 'recurring' &&
             price.billing_scheme == 'per_unit' &&
             price.recurring&.interval == 'month' &&
             price.recurring.interval_count == 1 &&
             price.recurring.usage_type == 'licensed' &&
             price.recurring.trial_period_days.to_i == 0
        raise Error, 'Preco invalido.'
      end

      session = Stripe::Checkout::Session.create(
        {
          mode: 'subscription',
          customer: membership.customer_id,
          payment_method_types: ['card'],
          line_items: [
            { price: price_id, quantity: 1 }
          ],
          success_url: base_url + '/subscription',
          cancel_url: base_url + '/subscription',
          client_reference_id: membership.id.to_s,
          subscription_data: {
            metadata: {
              membership_id: membership.id.to_s
            }
          }
        },
        options.merge(
          idempotency_key: "checkout-#{membership.attempt_key}"
        )
      )

      membership.update!(checkout_id: session.id)

      trusted_url!(session.url, 'checkout.stripe.com')
    end
  end

  def self.portal(membership)
    raise Error, 'Portal indisponível.' unless portal_enabled?
    raise Error, 'Nenhum cliente Stripe.' unless membership&.customer_id.present?
    session = Stripe::BillingPortal::Session.create(
      {customer: membership.customer_id, return_url: base_url + '/subscription'}, options
    )
    trusted_url!(session.url, 'billing.stripe.com')
  end
  def self.invoice(id)
    invoice = Stripe::Invoice.retrieve(id, options)
    membership = StripeMembership.find_by(customer_id: invoice.customer)
    return unless membership && invoice.subscription.present?
    membership.with_lock do
      invoice = Stripe::Invoice.retrieve(id, options)
      sub = Stripe::Subscription.retrieve(invoice.subscription, options)
      raise Error, 'Assinatura incompatível.' unless sub.customer == membership.customer_id && sub.metadata['membership_id'] == membership.id.to_s
      line = invoice.lines.data.find { |l| l.price&.id == price_id && l.quantity == 1 && !l.proration }
      charge = Stripe::Charge.retrieve(invoice.charge, options) if invoice.charge.present?
      valid = line && invoice.status == 'paid' && invoice.currency == 'brl' &&
        invoice.amount_paid == 1999 && charge && charge.paid && charge.captured &&
        charge.currency == 'brl' && charge.amount == 1999 && charge.amount_captured == 1999 &&
        charge.customer == membership.customer_id && charge.invoice == invoice.id &&
        charge.amount_refunded == 0 && !charge.disputed
      receipt = membership.stripe_receipts.find_or_initialize_by(invoice_id: invoice.id)
      receipt.update!(charge_id: invoice.charge, eligible: !!valid, period_end: valid ? Time.at(line.period.end).utc : nil)
      membership.update!(paid_until: membership.stripe_receipts.where(eligible: true).maximum(:period_end))
      if membership.subscription_id.blank? || membership.subscription_id == sub.id
        membership.update!(subscription_id: sub.id)
      end
    end
  end
  def self.completed(id)
    session = Stripe::Checkout::Session.retrieve(id, options)
    membership = StripeMembership.find_by(customer_id: session.customer)
    return unless membership && session.subscription.present?
    membership.with_lock do
      return unless membership.checkout_id == session.id && session.client_reference_id == membership.id.to_s && session.status == 'complete'
      membership.update!(subscription_id: session.subscription)
    end
  end
  def self.event(event)
    object = event.data.object
    case event.type
    when 'checkout.session.completed' then completed(object.id)
    when 'invoice.paid', 'invoice.payment_failed', 'invoice.voided' then invoice(object.id)
    when 'charge.refunded', 'charge.dispute.created', 'charge.dispute.closed'
      charge_id = event.type.start_with?('charge.dispute') ? object.charge : object.id
      charge = Stripe::Charge.retrieve(charge_id, options)
      invoice(charge.invoice) if charge.invoice.present?
    end
  end
end
