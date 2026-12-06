class CreateSubscriptions < ActiveRecord::Migration[8.1]
  def change
    create_table :subscriptions do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.string :external_reference, null: false
      t.string :provider_id
      t.string :checkout_url
      t.string :status, default: 'new', null: false
      t.datetime :paid_until
      t.timestamps
    end
    add_index :subscriptions, :external_reference, unique: true
    add_index :subscriptions, :provider_id, unique: true
  end
end
