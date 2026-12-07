class User < ApplicationRecord
  FREE_DAILY_ANSWER_LIMIT = 10

  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  enum :role, { student: 0, admin: 1 }

  has_many :attempts, dependent: :destroy
  has_many :answered_questions, through: :attempts, source: :question

  validates :name, presence: true, length: { minimum: 2, maximum: 100 }

  scope :active, -> { where(active: true) }

  def active_for_authentication?
    super && active?
  end

  has_one :subscription, dependent: :destroy

  has_one :stripe_membership, dependent: :destroy

  def paid_access?
    self[:paid_access] || (stripe_membership&.paid_until.present? && stripe_membership.paid_until > Time.current) || (subscription&.paid_until.present? && subscription.paid_until > Time.current)
  end

  def daily_answer_limit
    FREE_DAILY_ANSWER_LIMIT unless paid_access? || admin?
  end
end
