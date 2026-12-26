class SubscriptionsController < ApplicationController
  before_action :authenticate_user!
  before_action :require_checkout_enabled, only: :create
  before_action :require_portal_enabled, only: [:portal, :destroy]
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
  def require_checkout_enabled
    redirect_to subscription_path, alert: 'Contratação temporariamente indisponível.' unless StripeBilling.enabled?
  end
  def require_portal_enabled
    redirect_to subscription_path, alert: 'Portal temporariamente indisponível. Contate o suporte.' unless StripeBilling.portal_enabled?
  end
end
