class Admin::ExamImportsController < Admin::BaseController
  before_action :load_exams, only: [:new, :create]

  def index
    @exam_imports = ExamImport.includes(:exam, :user)
                              .order(created_at: :desc)
                              .limit(100)
  end

  def new
    @exam_import = ExamImport.new
  end

  def create
    @exam_import = ExamImport.new(exam_import_params)
    @exam_import.user = current_user
    @exam_import.status = "received"

    if @exam_import.save
      redirect_to admin_exam_import_path(@exam_import),
                  notice: "Documentos recebidos com sucesso."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def show
    @exam_import = ExamImport.find(params[:id])
  end

  private

  def load_exams
    @exams = Exam.order(year: :desc, name: :asc)
  end

  def exam_import_params
    params.require(:exam_import).permit(
      :exam_id,
      :classification_method,
      :notice_pdf,
      :exam_pdf,
      :answer_key_pdf
    )
  end
end