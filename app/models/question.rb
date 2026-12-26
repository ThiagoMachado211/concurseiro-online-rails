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

  def review_answer_valid?
    return correct_answer.blank? || %w[C E].include?(correct_answer) if annulled? && true_false?
    return %w[C E].include?(correct_answer) if true_false?

    alternatives = question_alternatives.reject(&:marked_for_destruction?).select { |a| a.text.present? }
    letters = alternatives.map(&:letter)
    letters.uniq.size >= 2 && (annulled? || letters.include?(correct_answer))
  end

  def review_batch_eligible?(include_annulled: false)
    pending_review? && true_false? && !outdated? &&
      (!annulled? || include_annulled) && review_answer_valid? &&
      topics.all? { |topic| topic.subject_id == subject_id }
  end

  def register_manual_review(user)
    self.pipeline_metadata = pipeline_metadata.merge(
      "manual_review" => { "reviewed_at" => Time.current.iso8601, "reviewed_by_id" => user.id }
    )
  end

  private

  def validate_published_true_false_answer?
    published? && true_false? && !annulled? &&
      (will_save_change_to_status? || will_save_change_to_correct_answer? ||
        will_save_change_to_modality? || will_save_change_to_annulled?)
  end
end
