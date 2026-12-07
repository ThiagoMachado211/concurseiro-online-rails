class StripeReceipt < ApplicationRecord
  belongs_to :stripe_membership
end
