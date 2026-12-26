class HistoryController < ApplicationController
  PERIODS = {
    "24h" => ["Últimas 24h", 24.hours],
    "7d" => ["Últimos 7 dias", 7.days],
    "15d" => ["Últimos 15 dias", 15.days],
    "30d" => ["Últimos 30 dias", 30.days],
    "90d" => ["Últimos 90 dias", 90.days],
    "total" => ["Total", nil]
  }.freeze
  PER_PAGE = 20

  before_action :authenticate_user!

  def index
    attempts = history_attempts
    @total_attempts = attempts.count
    graded = attempts.joins(:question).where(questions: { annulled: false }).where.not(correct: nil)
    counts_by_correctness = graded.group(:correct).count
    @page_count = [(@total_attempts + PER_PAGE - 1) / PER_PAGE, 1].max
    @page = params[:page].to_s.to_i.clamp(1, @page_count)
    @attempts = attempts.includes(question: [:subject, { exam: :exam_board }])
                        .order(created_at: :desc, id: :desc)
                        .offset((@page - 1) * PER_PAGE)
                        .limit(PER_PAGE)
                        .load

    @unique_questions = attempts.distinct.count(:question_id)
    @correct_attempts = counts_by_correctness.fetch(true, 0)
    @incorrect_attempts = counts_by_correctness.fetch(false, 0)

    @ungraded_attempts = @total_attempts - @correct_attempts - @incorrect_attempts
    graded_count = @correct_attempts + @incorrect_attempts
    @accuracy =
      if graded_count.positive?
        (@correct_attempts.to_f / graded_count * 100).round(1)
      else
        0
      end

    @performance_by_subject =
      graded.joins(question: :subject)
              .group("subjects.id", "subjects.name")
              .order("subjects.name")
              .pluck(
                "subjects.name",
                Arel.sql("COUNT(attempts.id)"),
                Arel.sql("SUM(CASE WHEN attempts.correct = TRUE THEN 1 ELSE 0 END)")
              )
  end

  private

  def history_attempts
    attempts = current_user.attempts
    now = Time.current
    return attempts.on_study_day(now) unless current_user.paid_access?

    @periods = PERIODS
    @period = PERIODS.key?(params[:period]) ? params[:period] : "total"
    duration = PERIODS.fetch(@period).last
    duration ? attempts.where(created_at: (now - duration)..now) : attempts
  end
end
