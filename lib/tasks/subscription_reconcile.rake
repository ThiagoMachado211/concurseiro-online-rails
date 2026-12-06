namespace :subscriptions do
  desc 'Reconcile a Mercado Pago authorized payment by invoice ID'
  task reconcile: :environment do
    SubscriptionSync.invoice(ENV.fetch('INVOICE_ID'))
  end
end
