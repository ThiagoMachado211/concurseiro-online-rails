class PastExamsController < ApplicationController
  before_action :authenticate_user!

  def index
    @exams = Exam.where(id: Question.published.select(:exam_id))
                 .includes(:exam_board, :institution, :position)
                 .order(year: :desc, name: :asc, id: :asc)
    progress = ExamStudyProgress.new(current_user)
    @progress = @exams.to_h { |exam| [exam.id, progress.for_exam(exam)] }
  end
end
