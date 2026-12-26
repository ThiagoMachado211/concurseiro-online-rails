require "test_helper"
require "csv"
require "tempfile"

class Admin::StructuredQuestionImportsTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @exam = exams(:one)
    @subject = subjects(:one)
    @topic = Topic.create!(subject: @subject, name: "Assunto exclusivo CSV")
    @header = StructuredQuestionImport::REQUIRED_HEADERS + ["texto_apoio"]
  end

  test "student is blocked from import and preview" do
    sign_in users(:one)
    get new_admin_structured_question_import_path
    assert_redirected_to root_url
    assert_no_difference("Question.count") do
      with_csv([row(901)]) do |file|
        post admin_structured_question_import_path, params: { exam_id: @exam.id, csv_file: file, operation: "import", confirm_import: "1" }
      end
    end
    assert_redirected_to root_url
  end

  test "preview is read only and confirmed import creates pending items with topic and context" do
    sign_in users(:two)
    data = [row(901), row(902, answer: "", annulled: "1")]
    assert_no_difference(["Question.count","QuestionContext.count"]) do
      with_csv(data) do |file|
        post admin_structured_question_import_path, params: { exam_id: @exam.id, csv_file: file, operation: "preview" }
      end
    end
    assert_response :success
    assert_select "h2", text: /Validação concluída/
    assert_difference("Question.count", 2) do
      assert_difference("QuestionContext.count", 1) do
        with_csv(data) do |file|
          post admin_structured_question_import_path, params: { exam_id: @exam.id, csv_file: file, operation: "import", confirm_import: "1" }
        end
      end
    end
    assert_redirected_to admin_questions_path(exam_id: @exam.id, status: "pending_review")
    first = @exam.questions.find_by!(number: 901)
    second = @exam.questions.find_by!(number: 902)
    assert first.pending_review?
    assert_equal [@topic.id], first.topic_ids
    assert_equal first.question_context_id, second.question_context_id
    assert second.annulled?
    assert_nil second.correct_answer

    assert_no_difference(["Question.count", "QuestionContext.count"]) do
      with_csv(data) do |file|
        post admin_structured_question_import_path, params: { exam_id: @exam.id, csv_file: file, operation: "import", confirm_import: "1" }
      end
    end
    assert_response :redirect
  end

  test "unconfirmed import and invalid rows never write" do
    sign_in users(:two)
    assert_no_difference(["Question.count","QuestionContext.count"]) do
      with_csv([row(901)]) do |file|
        post admin_structured_question_import_path, params: { exam_id: @exam.id, csv_file: file, operation: "import" }
      end
      assert_response :unprocessable_entity
      with_csv([row(901), row(902, answer: "A")]) do |file|
        post admin_structured_question_import_path, params: { exam_id: @exam.id, csv_file: file, operation: "import", confirm_import: "1" }
      end
      assert_response :unprocessable_entity
    end
  end

  test "conflicting existing number prevents importing even valid new rows" do
    sign_in users(:two)
    q = @exam.questions.create!(number: 901, subject: @subject, statement: "Original", modality: :true_false, status: :pending_review, correct_answer: "C")
    assert_no_difference("Question.count") do
      with_csv([row(902), row(901)]) do |file|
        post admin_structured_question_import_path, params: { exam_id: @exam.id, csv_file: file, operation: "import", confirm_import: "1" }
      end
    end
    assert_response :unprocessable_entity
    assert_equal "Original", q.reload.statement
  end

  private

  def row(number, answer: "C", annulled: "0")
    [number.to_s, @subject.name, @topic.name, "Enunciado fictício #{number}",
     answer, annulled, "0", "Fonte fictícia para teste", "Contexto comum de teste"]
  end

  def with_csv(rows)
    content = CSV.generate(col_sep: ";") { |csv| csv << @header; rows.each { |row| csv << row } }
    Tempfile.create(["structured-import", ".csv"]) do |tmp|
      tmp.binmode
      tmp.write(content)
      tmp.flush
      tmp.rewind
      file = Rack::Test::UploadedFile.new(tmp.path, "text/csv")
      yield file
    end
  end
end
