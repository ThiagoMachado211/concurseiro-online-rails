require "test_helper"
class Admin::QuestionsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  test "admin can filter questions" do
    sign_in users(:two)
    get admin_questions_path, params: {status: 'pending_review', keyword: 'MyText', per_page: 25}
    assert_response :success
  end
  test "student cannot publish batch" do
    sign_in users(:one)
    post publish_batch_admin_questions_path, params: {question_ids: [questions(:one).id], review_confirmed: '1'}
    assert_redirected_to root_url
    assert questions(:one).reload.pending_review?
  end
  test "invalid batch is not published" do
    sign_in users(:two)
    post publish_batch_admin_questions_path, params: {question_ids: [questions(:one).id], review_confirmed: '1'}
    assert_redirected_to admin_questions_path(status: 'pending_review')
    assert questions(:one).reload.pending_review?
  end
  test "confirmed valid batch publishes" do
    sign_in users(:two)
    q = questions(:one)
    q.update!(correct_answer: 'C')
    post publish_batch_admin_questions_path, params: {question_ids: [q.id], review_confirmed: '1'}
    assert_redirected_to admin_questions_path(status: 'pending_review')
    assert q.reload.published?
  end
end
