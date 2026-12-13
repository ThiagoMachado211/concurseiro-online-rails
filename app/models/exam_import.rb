class ExamImport < ApplicationRecord
  belongs_to :exam
  belongs_to :user

  has_many :questions, dependent: :restrict_with_error

  has_one_attached :notice_pdf
  has_one_attached :exam_pdf
  has_one_attached :answer_key_pdf

  STATUSES = %w[
    received queued processing classifying
    pending_review completed failed
  ].freeze

  validates :status, inclusion: { in: STATUSES }

  validates :classification_method,
            inclusion: { in: %w[rules ai] }

  validates :progress,
            numericality: {
              greater_than_or_equal_to: 0,
              less_than_or_equal_to: 100
            }

  validate :validate_pdf_documents

  private

  def validate_pdf_documents
    %i[notice_pdf exam_pdf answer_key_pdf].each do |name|
      document = public_send(name)

      unless document.attached?
        errors.add(name, "deve ser enviado")
        next
      end

      unless document.blob.content_type == "application/pdf"
        errors.add(name, "deve ser um PDF")
      end

      if document.blob.byte_size > 30.megabytes
        errors.add(name, "deve ter no maximo 30 MB")
      end
    end
  end
end