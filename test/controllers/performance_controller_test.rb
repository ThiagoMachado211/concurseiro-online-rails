require "test_helper"

class PerformanceControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  test "free user keeps history and cannot open the paid dashboard" do
    sign_in users(:one)

    get history_url
    assert_response :success
    assert_select "nav a[href=?]", performance_path, count: 0

    get performance_url
    assert_redirected_to history_url
  end

  test "paid user sees activity, trend and study topics from their own attempts" do
    student = users(:one)
    student.update!(paid_access: true)
    sign_in student
    QuestionTopic.find_or_create_by!(question: questions(:one), topic: topics(:one))
    attempts(:one).update!(created_at: Time.current)
    student.attempts.create!(question: questions(:one), answer: "C", correct: true)
    student.attempts.create!(question: questions(:two), answer: "E", correct: false, created_at: 40.days.ago)

    get performance_url(days: 7)

    assert_response :success
    assert_select ".metric-value", count: 4 do |values|
      assert_equal %w[1 1 1 2], values.map { |value| value.text.strip }
    end
    assert_select "nav a[href=?]", performance_path, text: "Desempenho"
    assert_select "svg polyline", count: 1
    assert_select "a[href=?]", questions_path(topic_id: topics(:one).id, exclude_annulled: "1", exclude_outdated: "1")
    assert_select "h2", text: "Evolução em #{subjects(:one).name}"
  end
end
