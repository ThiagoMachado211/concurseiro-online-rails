class ExamStudyProgress
  def initialize(user)
    @user = user
  end

  def ordered_questions(exam)
    exam.questions.published.order(Arel.sql("questions.number ASC NULLS LAST"), :id)
  end

  def for_exam(exam)
    ids = ordered_questions(exam).pluck(:id)
    answered_ids = @user.attempts.where(question_id: ids).distinct.pluck(:question_id)
    answered = answered_ids.to_h { |id| [id, true] }
    first_pending = ids.index { |id| !answered.key?(id) }
    { total: ids.length, answered: answered_ids.length,
      resume_page: first_pending ? first_pending + 1 : 1 }
  end
end
