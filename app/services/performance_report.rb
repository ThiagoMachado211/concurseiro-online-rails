class PerformanceReport
  def initialize(user, today:)
    @attempts = user.attempts
    @today = today
    @zone = ActiveSupport::TimeZone[Attempt::STUDY_TIME_ZONE]
  end

  def activity(days)
    attempts = during(days)
    {
      answered: attempts.distinct.count(:question_id),
      correct: attempts.joins(:question).where(correct: true, questions: { annulled: false }).distinct.count(:question_id)
    }
  end

  def subjects(days)
    graded(days).joins(question: :subject)
                .group("subjects.id", "subjects.name")
                .pluck("subjects.id", "subjects.name", Arel.sql("COUNT(*)"), Arel.sql("COUNT(*) FILTER (WHERE attempts.correct)"))
                .map { |id, name, total, hits| { id: id, name: name, total: total, hits: hits, accuracy: percentage(hits, total) } }
                .sort_by { |row| [-(row[:hits].fdiv(row[:total])), -row[:total], row[:name]] }
  end

  def topics(days)
    graded(days).joins(question: { topics: :subject })
                .group("topics.id", "topics.name", "subjects.name")
                .order(Arel.sql("COUNT(*) FILTER (WHERE NOT attempts.correct) DESC"), "topics.name", "topics.id")
                .having("COUNT(*) FILTER (WHERE NOT attempts.correct) > 0")
                .limit(5)
                .pluck("topics.id", "topics.name", "subjects.name", Arel.sql("COUNT(*) FILTER (WHERE NOT attempts.correct)"))
  end

  def trend(days, subject_id)
    entries = graded(days).where(questions: { subject_id: subject_id }).pluck(:created_at, :correct)
    entries.group_by { |timestamp, _| timestamp.in_time_zone(@zone).to_date }
           .sort_by(&:first)
           .map do |date, attempts|
      [date, percentage(attempts.count { |_, correct| correct }, attempts.size)]
    end
  end

  private

  def during(days)
    @attempts.where(created_at: midnight(@today - (days - 1))...midnight(@today + 1))
  end

  def graded(days)
    during(days).joins(:question).where(questions: { annulled: false }).where.not(correct: nil)
  end

  def midnight(date)
    @zone.local(date.year, date.month, date.day)
  end

  def percentage(hits, total)
    (100.0 * hits / total).round(1)
  end
end
