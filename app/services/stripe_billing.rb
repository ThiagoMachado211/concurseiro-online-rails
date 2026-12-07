class StripeBilling
  class Error < StandardError; end
  VERSION = '2024-06-20'
  def self.enabled?
    ENV['STRIPE_ENABLED'] == 'true' && %w[STRIPE_SECRET_KEY STRIPE_PRICE_ID STRIPE_WEBHOOK_SECRET APP_BASE_URL].all? { |k| ENV[k].present? }
  end
  def self.options
    { api_key: ENV.fetch('STRIPE_SECRET_KEY'), stripe_version: VERSION }
  end
  def self.price_id
    ENV.fetch('STRIPE_PRICE_ID')
  end
  def self.base_url
    ENV.fetch('APP_BASE_URL').delete_suffix('/')
  end
  def self.checkout(user)
    membership = user.with_lock do
      user.reload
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

        return session.url if session.status == 'open'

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

        return session.url if session.status == 'open'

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
             price.recurring&.interval == 'month' &&
             price.recurring.interval_count == 1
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

      session.url
    end
  end

  def self.portal(membership)
    raise Error, 'Nenhum cliente Stripe.' unless membership&.customer_id.present?
    Stripe::BillingPortal::Session.create({customer: membership.customer_id, return_url: base_url + '/subscription'}, options).url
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
      valid = line && invoice.status == 'paid' && invoice.currency == 'brl' && invoice.amount_paid == 1999 && charge && charge.paid && charge.currency == 'brl' && charge.amount == 1999 && charge.amount_refunded == 0 && !charge.disputed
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
