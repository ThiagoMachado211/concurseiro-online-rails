class Subscription < ApplicationRecord
  belongs_to :user
  has_many :subscription_payments, dependent: :destroy
end
