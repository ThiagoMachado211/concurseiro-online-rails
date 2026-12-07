class SubscriptionsController < ApplicationController
  before_action :authenticate_user!
  before_action :require_enabled, except: :show
  rescue_from Stripe::StripeError, StripeBilling::Error do |e|
    Rails.logger.warn("Stripe billing error: #{e.class}")
    redirect_to subscription_path, alert: 'Não foi possível concluir a operação. Tente novamente ou contate o suporte.'
  end
  def show
    @membership = current_user.stripe_membership
  end
  def create
    redirect_to StripeBilling.checkout(current_user), allow_other_host: true
  end
  def portal
    redirect_to StripeBilling.portal(current_user.stripe_membership), allow_other_host: true
  end
  def destroy
    portal
  end
  def refresh
    redirect_to subscription_path
  end
  private
  def require_enabled
    redirect_to subscription_path, alert: 'Pagamentos indisponíveis.' unless StripeBilling.enabled?
  end
end
