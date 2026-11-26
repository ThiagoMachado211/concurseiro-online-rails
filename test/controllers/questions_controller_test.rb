require "test_helper"

class QuestionsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  test "signed in student can get published questions" do
    sign_in users(:one)
    questions(:one).update!(status: :published, correct_answer: "C")

    get questions_url
    assert_response :success
  end

  test "filters only offer values from published questions" do
    sign_in users(:one)
    questions(:one).update!(status: :published, correct_answer: "C")
    exams(:one).update!(year: 2021)
    exams(:two).update!(year: 2024, level: :higher_education)
    questions(:two).update!(modality: :multiple_choice, difficulty: :hard, annulled: true, outdated: true)

    get questions_url

    assert_response :success
    {
      subject_id: [subjects(:one).id, subjects(:two).id],
      topic_id: [topics(:one).id, topics(:two).id],
      exam_board_id: [exam_boards(:one).id, exam_boards(:two).id],
      institution_id: [institutions(:one).id, institutions(:two).id],
      position_id: [positions(:one).id, positions(:two).id],
      year: [2021, 2024],
      level: %w[elementary higher_education],
      modality: %w[true_false multiple_choice],
      difficulty: %w[easy hard]
    }.each do |filter, (available, unavailable)|
      assert_select "select[name=?] option[value=?]", filter.to_s, available.to_s, count: 1
      assert_select "select[name=?] option[value=?]", filter.to_s, unavailable.to_s, count: 0
    end
    assert_select "input[type=checkbox][name=exclude_annulled]", count: 0
    assert_select "input[type=checkbox][name=exclude_outdated]", count: 0
  end

  test "free student can submit ten answers per Brasília day" do
    travel_to Time.utc(2026, 11, 26, 3, 5) do
      student = users(:one)
      sign_in student
      question = questions(:one)
      question.update!(status: :published, correct_answer: "C")
      attempts(:one).update!(created_at: 20.minutes.ago)
      9.times { student.attempts.create!(question: question, answer: "C", correct: true) }

      assert_difference -> { student.attempts.on_study_day.count }, 1 do
        post answer_question_url(question), params: { answer: "C" }
      end

      assert_no_difference -> { student.attempts.count } do
        post answer_question_url(question), params: { answer: "C", subject_id: question.subject_id }
      end
      assert_redirected_to questions_url(subject_id: question.subject_id)
      follow_redirect!
      assert_select ".answer-quota", text: /Limite de respostas atingido/
      assert_select ".question-card form", count: 0
    end
  end

  test "paid student can submit more than ten daily answers" do
    student = users(:one)
    student.update!(paid_access: true)
    sign_in student
    question = questions(:one)
    question.update!(status: :published, correct_answer: "C")
    10.times { student.attempts.create!(question: question, answer: "C", correct: true) }

    assert_difference -> { student.attempts.count }, 1 do
      post answer_question_url(question), params: { answer: "C" }
    end
    assert_redirected_to questions_url(answered: question.id)
  end

  test "answer keeps form filters and shows the student's latest result" do
    student = users(:one)
    sign_in student
    question = questions(:one)
    question.update!(status: :published, correct_answer: "C")
    users(:two).attempts.create!(question: question, answer: "E", correct: false, created_at: 1.minute.from_now)

    assert_difference -> { student.attempts.count } do
      post answer_question_url(question), params: { answer: "C", subject_id: question.subject_id }
    end

    assert_redirected_to questions_url(subject_id: question.subject_id, answered: question.id)
    follow_redirect!
    assert_select ".answer-feedback-success", count: 1
  end
end
