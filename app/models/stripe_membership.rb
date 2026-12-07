class StripeMembership < ApplicationRecord
  belongs_to :user
  has_many :stripe_receipts, dependent: :destroy
end
