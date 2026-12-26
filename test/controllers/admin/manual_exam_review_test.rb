require "test_helper"

class Admin::ManualExamReviewTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup { sign_in users(:two) }

  test "admin can create and edit exam level using actual model attribute" do
    get new_admin_exam_path
    assert_response :success
    assert_select "select[name='exam[level]'] option[value='higher_education']"
    assert_difference("Exam.count") do
      post admin_exams_path, params: { exam: { name: "Nova prova fictícia", year: 2026,
        exam_board_id: exam_boards(:one).id, institution_id: institutions(:one).id,
        position_id: positions(:one).id, level: "higher_education" } }
    end
    assert_redirected_to admin_exams_path
    exam = Exam.find_by!(name: "Nova prova fictícia")
    assert exam.higher_education?
    get admin_exams_path
    assert_response :success
    assert_select "tr[data-exam-id=?] a[href=?]", exam.id.to_s, new_admin_structured_question_import_path(exam_id: exam.id)
    patch admin_exam_path(exam), params: { exam: { level: "technical" } }
    assert_redirected_to admin_exams_path
    assert exam.reload.technical?
  end

  test "annulled batch item requires explicit confirmation and preserves nil correct answer" do
    q = questions(:one)
    q.update!(status: :pending_review, modality: :true_false, annulled: true, outdated: false, correct_answer: nil)
    post publish_batch_admin_questions_path, params: { question_ids: [q.id], review_confirmed: "1" }
    assert q.reload.pending_review?
    post publish_batch_admin_questions_path, params: { question_ids: [q.id], review_confirmed: "1", include_annulled: "1", review_exam_id: q.exam_id }
    assert_redirected_to admin_questions_path(status: "pending_review", exam_id: q.exam_id)
    assert q.reload.published?
    assert_nil q.correct_answer
    assert_equal users(:two).id, q.pipeline_metadata.dig("manual_review", "reviewed_by_id")
  end

  test "manual publishing requires explicit review" do
    q = questions(:one)
    q.update!(status: :pending_review, modality: :true_false, annulled: false, outdated: false, correct_answer: "C")
    patch admin_question_path(q), params: { question: { status: "published" } }
    assert_response :unprocessable_entity
    assert q.reload.pending_review?
    patch admin_question_path(q), params: { question: { status: "published" }, manual_review_confirmed: "1" }
    assert_redirected_to admin_question_path(q)
    assert q.reload.published?
  end
end
