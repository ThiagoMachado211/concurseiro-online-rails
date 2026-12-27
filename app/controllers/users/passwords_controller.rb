class Users::PasswordsController < Devise::PasswordsController
  rate_limit to: 5, within: 15.minutes, only: :create
  before_action :require_recovery_configuration, only: :create

  private

  def require_recovery_configuration
    return if CommercialPolicy.recovery_available?

    redirect_to support_path, alert: "Recuperação por e-mail temporariamente indisponível. Consulte o suporte.", status: :see_other
  end
end
