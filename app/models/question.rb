class Question < ApplicationRecord
  belongs_to :exam
  belongs_to :exam_import, optional: true
  belongs_to :subject
  belongs_to :question_context, optional: true

  has_many :question_alternatives,
           dependent: :destroy

  has_many :question_topics,
           dependent: :destroy

  has_many :topics,
           through: :question_topics

  has_many :attempts,
           dependent: :restrict_with_error

  accepts_nested_attributes_for :question_alternatives,
                              allow_destroy: true,
                              reject_if: proc { |attributes|
                                attributes["text"].blank?
                              }

  enum :modality, {
    multiple_choice: 0,
    true_false: 1
  }

  enum :difficulty, {
    not_defined: 0,
    easy: 1,
    medium: 2,
    hard: 3
  }

  enum :status, {
    draft: 0,
    pending_review: 1,
    published: 2,
    archived: 3
  }

  validates :statement, presence: true
  validates :source, length: { maximum: 400 }, allow_nil: true
  validates :correct_answer, inclusion: { in: %w[C E], message: "deve ser Certo ou Errado" },
            if: :validate_published_true_false_answer?

  validates :number,
            uniqueness: { scope: :exam_id },
            allow_nil: true

  def public_id
    format("Q%06d", id)
  end

  private

  def validate_published_true_false_answer?
    published? && true_false? && !annulled? &&
      (will_save_change_to_status? || will_save_change_to_correct_answer? ||
        will_save_change_to_modality? || will_save_change_to_annulled?)
  end
end
