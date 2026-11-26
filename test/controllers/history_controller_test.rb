require "test_helper"

class HistoryControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  test "free student sees the Brasília calendar day even with a paid filter in the URL" do
    travel_to Time.utc(2026, 11, 26, 3, 5) do
      student = users(:one)
      sign_in student
      attempts(:one).update!(created_at: 20.minutes.ago)
      student.attempts.create!(question: questions(:two), answer: "C", correct: true)

      get history_url(period: "total")

      assert_response :success
      assert_select "nav[aria-label='Período do histórico']", count: 0
      assert_select ".attempt-row", count: 1
      assert_select ".attempt-row time", text: "26/11/2026 às 00:05"
      assert_select ".metric-value", text: "100,0%"
    end
  end

  test "paid student can change the period for the list and metrics" do
    travel_to Time.utc(2026, 11, 26, 3, 5) do
      student = users(:one)
      student.update!(paid_access: true)
      sign_in student
      attempts(:one).update!(created_at: 24.hours.ago)
      [2, 10, 20, 60, 100].each do |days|
        student.attempts.create!(question: questions(:two), answer: "C", correct: true, created_at: days.days.ago)
      end

      { "24h" => 1, "7d" => 2, "15d" => 3, "30d" => 4, "90d" => 5, "total" => 6 }.each do |period, count|
        get history_url(period: period)

        assert_response :success
        assert_select "nav[aria-label='Período do histórico'] a[aria-current=page][href=?]", history_path(period: period)
        assert_select ".attempt-row", count: count
      end
    end
  end

  test "paid student can navigate to answers beyond the first page" do
    student = users(:one)
    student.update!(paid_access: true)
    sign_in student
    20.times { student.attempts.create!(question: questions(:one), answer: "C", correct: true) }

    get history_url(period: "total")
    assert_select ".attempt-row", count: 20
    assert_select "a[href=?]", history_path(period: "total", page: 2), text: "Próxima"

    get history_url(period: "total", page: 2)
    assert_select ".attempt-row", count: 1
  end
end
