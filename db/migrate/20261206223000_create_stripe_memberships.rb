class CreateStripeMemberships < ActiveRecord::Migration[8.1]
  def change
    create_table :stripe_memberships do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.string :customer_id
      t.string :subscription_id
      t.string :checkout_id
      t.string :attempt_key
      t.datetime :attempt_started_at
      t.datetime :paid_until
      t.timestamps
    end
    add_index :stripe_memberships, :customer_id, unique: true
    add_index :stripe_memberships, :subscription_id, unique: true
    create_table :stripe_receipts do |t|
      t.references :stripe_membership, null: false, foreign_key: true
      t.string :invoice_id, null: false
      t.string :charge_id
      t.datetime :period_end
      t.boolean :eligible, default: false, null: false
      t.timestamps
    end
    add_index :stripe_receipts, :invoice_id, unique: true
    add_index :stripe_receipts, :charge_id
  end
end
