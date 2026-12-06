class SubscriptionsController < ApplicationController
  before_action :authenticate_user!
  before_action :require_enabled, except: :show
  rescue_from MercadoPagoClient::Error do
    redirect_to subscription_path, alert: 'Não foi possível consultar o Mercado Pago. Não repita uma contratação pendente; contate o suporte.'
  end
  def show
    @subscription = current_user.subscription
  end
  def create
    url = nil
    current_user.with_lock do
      s = current_user.subscription || current_user.create_subscription!(external_reference: SecureRandom.uuid)
      if s.status == 'new'
        s.update!(status: 'creating')
      else
        url = s.checkout_url if s.status == 'pending'
        next
      end
      # Persist the attempt before the external request, outside this transaction.
      @new_subscription = s
    end
    if @new_subscription
      s = @new_subscription
      data = MercadoPagoClient.request(:post, '/preapproval', {
        reason: 'Concurseiro Online Premium', external_reference: s.external_reference,
        payer_email: current_user.email, back_url: ENV.fetch('APP_BASE_URL') + '/subscription',
        auto_recurring: {frequency: 1, frequency_type: 'months', transaction_amount: 19.99, currency_id: 'BRL'}, status: 'pending'
      })
      url = data.fetch('init_point')
      s.update!(provider_id: data.fetch('id'), checkout_url: url, status: 'pending')
    end
    if url && URI.parse(url).scheme == 'https' && URI.parse(url).host == 'www.mercadopago.com.br'
      redirect_to url, allow_other_host: true
    else
      redirect_to subscription_path, alert: 'Contratação indisponível ou já iniciada.'
    end
  end
  def refresh
    s = current_user.subscription
    SubscriptionSync.call(s) if s&.provider_id.present?
    redirect_to subscription_path
  end
  def destroy
    s = current_user.subscription
    if s&.provider_id.present?
      MercadoPagoClient.request(:put, '/preapproval/' + CGI.escape(s.provider_id), {status: 'cancelled'})
      s.update!(status: 'cancelled')
    end
    redirect_to subscription_path, notice: 'Solicitação de cancelamento concluída.'
  end
  private
  def require_enabled
    redirect_to subscription_path, alert: 'Pagamentos indisponíveis.' unless MercadoPagoClient.enabled?
  end
end
