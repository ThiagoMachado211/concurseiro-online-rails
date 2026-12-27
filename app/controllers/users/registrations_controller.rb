class Users::RegistrationsController < Devise::RegistrationsController
  rate_limit to: 10, within: 15.minutes, only: :create
  before_action :require_public_configuration, :require_terms_acceptance, only: :create

  # Devise's default destroy would remove local Stripe and legacy billing
  # records without stopping the remote recurring subscription.
  def destroy
    # Use the same user row lock as StripeBilling.checkout, so a concurrent
    # checkout cannot create billing records between the check and deletion.
    deleted = resource.with_lock do
      if resource.admin? || resource.paid_access? || resource.stripe_membership.present? ||
         resource.subscription.present?
        redirect_to support_path, alert: "Para excluir esta conta, solicite atendimento. O cancelamento de cobranças e a preservação de registros necessários precisam ser verificados.", status: :see_other
        false
      elsif params[:confirm_account_deletion] != "1" ||
            !resource.valid_password?(params[:current_password].to_s)
        redirect_to edit_user_registration_path, alert: "Confirme a exclusão e informe a senha atual.", status: :see_other
        false
      else
        resource.destroy!
        true
      end
    end
    return unless deleted

    Devise.sign_out_all_scopes ? sign_out : sign_out(resource_name)
    redirect_to root_path, notice: "Conta excluída.", status: :see_other
  rescue ActiveRecord::RecordNotDestroyed, ActiveRecord::InvalidForeignKey
    redirect_to support_path, alert: "Não foi possível excluir automaticamente a conta. Solicite atendimento.", status: :see_other
  end

  private

  def require_public_configuration
    return if CommercialPolicy.registration_open?

    redirect_to new_user_registration_path, alert: "Cadastro temporariamente indisponível.", status: :see_other
  end

  def require_terms_acceptance
    return if params.dig(:user, :terms_accepted) == "1"

    redirect_to new_user_registration_path, alert: "Leia e aceite os Termos de Uso para criar sua conta.", status: :see_other
  end
end
