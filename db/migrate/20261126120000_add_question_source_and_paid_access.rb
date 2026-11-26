class AddQuestionSourceAndPaidAccess < ActiveRecord::Migration[8.1]
  def change
    add_column :questions, :source, :string
    add_column :users, :paid_access, :boolean, default: false, null: false
  end
end
