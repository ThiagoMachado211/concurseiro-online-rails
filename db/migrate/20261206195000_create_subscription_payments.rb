class CreateSubscriptionPayments < ActiveRecord::Migration[8.1]
  def change
    create_table :subscription_payments do |t|
      t.references :subscription, null: false, foreign_key: true
      t.string :provider_id, null: false
      t.string :status, null: false
      t.datetime :approved_at
      t.datetime :period_end
      t.timestamps
    end
    add_index :subscription_payments, :provider_id, unique: true
  end
end
