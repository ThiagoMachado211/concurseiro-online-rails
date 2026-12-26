class HomeController < ApplicationController
  def index
    return redirect_to admin_root_path if current_user&.admin?

    published = Question.published
    @available_questions = published.count
    @available_subjects = Subject.where(id: published.select(:subject_id)).order(:name).limit(8)
    return unless user_signed_in?

    @daily_summary = !current_user.paid_access?
    attempts = @daily_summary ? current_user.attempts.on_study_day : current_user.attempts
    @answered_questions = attempts.distinct.count(:question_id)
    @correct_questions = attempts.correct.joins(:question).where(questions: { annulled: false }).distinct.count(:question_id)
  end
end
