require "test_helper"

class CandidateExperienceTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @student = users(:one)
    @student.attempts.delete_all
    @student.update!(paid_access: false)
    @exam = exams(:one)
    Question.update_all(status: Question.statuses.fetch("draft"))
    @first = create_item(901)
    @second = create_item(902)
    @third = create_item(903)
  end

  test "catalogue requires authentication" do
    get past_exams_url
    assert_redirected_to new_user_session_url
  end

  test "catalogue shows only exams with published questions and distinct personal progress" do
    2.times { @student.attempts.create!(question: @first, answer: "C", correct: true) }
    users(:two).attempts.create!(question: @second, answer: "C", correct: true)
    sign_in @student
    get past_exams_url
    assert_response :success
    assert_select "[data-exam-id=?]", @exam.id.to_s, count: 1 do
      assert_select "strong", text: "1 de 3 questões disponíveis respondidas"
      assert_select "a[href=?]", questions_path(exam_id: @exam.id), text: "Continuar estudo"
    end
    assert_select "[data-exam-id=?]", exams(:two).id.to_s, count: 0
  end

  test "exam starts at first unanswered item and preserves feedback and sequence" do
    @student.attempts.create!(question: @first, answer: "C", correct: true)
    sign_in @student
    get questions_url(exam_id: @exam.id)
    assert_response :success
    assert_select ".question-card[data-question-id=?]", @second.id.to_s, count: 1
    assert_select ".question-card", count: 1
    assert_select "input[name=page][value='2']", count: 1
    post answer_question_url(@second), params: { answer: "C", exam_id: @exam.id, page: 2 }
    follow_redirect!
    assert_select ".answer-feedback-success", count: 1
    assert_select "a[href=?]", questions_path(exam_id: @exam.id, page: 3), text: "Próxima questão"
    get questions_url(exam_id: @exam.id)
    assert_select ".question-card[data-question-id=?]", @third.id.to_s, count: 1
  end

  test "standalone questions paginate and answer redirect retains filters and page" do
    12.times { |i| create_item(1000 + i) }
    sign_in @student
    get questions_url(subject_id: @first.subject_id)
    assert_response :success
    assert_select ".results-count strong", text: "15"
    assert_select ".question-card", count: 10
    get questions_url(subject_id: @first.subject_id, page: 2)
    assert_select ".question-card", count: 5
    assert_select ".question-card[data-question-id=?]", @first.id.to_s, count: 1
    assert_select "a[href=?]", questions_path(subject_id: @first.subject_id, page: 1), text: "Anterior"
    post answer_question_url(@first), params: { answer: "C", subject_id: @first.subject_id, page: 2 }
    assert_redirected_to questions_url(subject_id: @first.subject_id, page: 2, answered: @first.id)
    follow_redirect!
    assert_select ".answer-feedback-success", count: 1
  end

  test "direct answer cannot bypass exam ownership or publication" do
    sign_in @student
    hidden = create_item(904, status: :draft)
    assert_no_difference -> { @student.attempts.count } do
      post answer_question_url(@first), params: { answer: "C", exam_id: exams(:two).id }
      assert_redirected_to past_exams_url
      post answer_question_url(hidden), params: { answer: "C", exam_id: @exam.id }
      assert_response :not_found
    end
    get questions_url(exam_id: exams(:two).id)
    assert_response :not_found
  end

  test "exam mode honors free plan quota" do
    sign_in @student
    User::FREE_DAILY_ANSWER_LIMIT.times do
      @student.attempts.create!(question: @first, answer: "C", correct: true)
    end
    get questions_url(exam_id: @exam.id)
    assert_select ".answer-quota", text: /Limite de respostas atingido/
    assert_select ".question-card form", count: 0
    assert_no_difference -> { @student.attempts.count } do
      post answer_question_url(@second), params: { answer: "C", exam_id: @exam.id, page: 2 }
    end
  end

  test "annulled item consumes quota but does not count as an error or affect accuracy" do
    sign_in @student
    @second.update!(annulled: true)
    @student.attempts.create!(question: @first, answer: "C", correct: true)
    post answer_question_url(@second), params: { answer: "E", exam_id: @exam.id, page: 2 }
    assert_nil @student.attempts.order(:id).last.correct
    follow_redirect!
    assert_select ".answer-feedback-warning", count: 1
    get history_url
    assert_select ".attempt-status", text: "Anulada"
    assert_select ".metric-value", text: "100,0%"
    assert_select ".answer-quota", text: /1 resposta/
  end

  private

  def create_item(number, status: :published)
    Question.create!(exam: @exam, subject: subjects(:one), number: number,
                     statement: "Item de teste #{number}", modality: :true_false,
                     correct_answer: "C", status: status)
  end
end
