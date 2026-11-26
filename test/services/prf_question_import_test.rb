require "test_helper"

class PrfQuestionImportTest < ActiveSupport::TestCase
  test "imports all PRF questions into separate lots and preserves reviewed records on rerun" do
    assert_difference -> { Question.pending_review.count }, 875 do
      assert_equal 875, PrfQuestionImport.call
    end

    questions = Question.where(source: "questoes_prf.json")
    assert_equal 12, questions.distinct.count(:exam_id)
    question = questions.first
    question.update!(status: :published, statement: "Enunciado revisado")

    assert_no_difference -> { Question.count } do
      assert_equal 0, PrfQuestionImport.call
    end
    assert question.reload.published?
    assert_equal "Enunciado revisado", question.statement
  end
end
