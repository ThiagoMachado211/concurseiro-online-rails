class SubscriptionSync
  def self.call(s)
    s.with_lock do
      data = MercadoPagoClient.request(:get, '/preapproval/' + CGI.escape(s.provider_id))
      raise MercadoPagoClient::Error unless data['external_reference'] == s.external_reference && data['id'].to_s == s.provider_id
      s.update!(status: data.fetch('status'))
    end
  end

  def self.invoice(id)
    invoice = MercadoPagoClient.request(:get, '/authorized_payments/' + CGI.escape(id.to_s))
    s = Subscription.find_by(provider_id: invoice.fetch('preapproval_id').to_s)
    return unless s
    s.with_lock do
      invoice = MercadoPagoClient.request(:get, '/authorized_payments/' + CGI.escape(id.to_s))
      raise MercadoPagoClient::Error unless invoice['preapproval_id'].to_s == s.provider_id
      pid = invoice.dig('payment', 'id')
      return if pid.blank?
      payment = MercadoPagoClient.request(:get, '/v1/payments/' + CGI.escape(pid.to_s))
      raise MercadoPagoClient::Error unless payment['id'].to_s == pid.to_s
      valid = payment['status'] == 'approved' && payment['currency_id'] == 'BRL' && BigDecimal(payment['transaction_amount'].to_s) == BigDecimal('19.99') && payment['transaction_amount_refunded'].to_f.zero? && invoice['status'] == 'processed'
      record = s.subscription_payments.find_or_initialize_by(provider_id: pid.to_s)
      approved = valid ? Time.iso8601(payment.fetch('date_approved')) : nil
      record.update!(status: valid ? 'approved' : 'ineligible', approved_at: approved, period_end: approved && approved.advance(months: 1))
      s.update!(paid_until: s.subscription_payments.where(status: 'approved').maximum(:period_end))
    end
  end
end
