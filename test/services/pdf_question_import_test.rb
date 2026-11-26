require "test_helper"

class PdfQuestionImportTest < ActiveSupport::TestCase
  class ImportWithExtractedText < PdfQuestionImport
    private

    def extract_text
      <<~TEXT
        QUESTÃO 1
        Enunciado com número já cadastrado na prova.
        ITEM 2
        Enunciado novo que precisa de revisão e gabarito.
      TEXT
    end
  end

  test "keeps existing questions and stages new PDF items exactly once" do
    Tempfile.create(["exam", ".pdf"]) do |file|
      file.write("%PDF-1.4")
      file.flush
      upload = ActionDispatch::Http::UploadedFile.new(tempfile: file, filename: "exam.pdf")
      exam = exams(:one)
      import = ImportWithExtractedText.new(exam: exam, subject: subjects(:one), upload: upload, source: "https://example.test/prova")

      assert_equal [1, 1], import.call
      assert_equal [0, 2], import.call
      question = exam.questions.find_by!(number: 2)
      assert question.pending_review?
      assert_equal "https://example.test/prova", question.source
      assert_not question.update(status: :published)
      assert question.update(status: :published, correct_answer: "C")
    end
  end
end
