class QuestionContext < ApplicationRecord
  belongs_to :parent, class_name: 'QuestionContext', optional: true
  has_many :questions, dependent: :restrict_with_error
  validates :external_id, presence: true, uniqueness: true
  validates :body, presence: true
end
