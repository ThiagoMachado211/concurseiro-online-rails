namespace :users do
  desc "Ativa ou desativa o acesso pago por e-mail (PAID_ACCESS=true ou false)"
  task paid_access: :environment do
    email = ENV.fetch("USER_EMAIL").strip.downcase
    access = ENV.fetch("PAID_ACCESS")
    abort "Informe PAID_ACCESS=true ou PAID_ACCESS=false." unless %w[true false].include?(access)

    User.find_by!(email: email).update!(paid_access: access == "true")
    puts "Acesso pago atualizado."
  end
end
