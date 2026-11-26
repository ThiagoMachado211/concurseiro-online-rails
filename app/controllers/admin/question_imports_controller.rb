class Admin::QuestionImportsController < Admin::BaseController
  before_action :load_options

  def new
  end

  def create
    @exam_id = params[:exam_id]
    @subject_id = params[:subject_id]
    @source = params[:source]
    exam = Exam.find_by(id: @exam_id)
    subject = Subject.find_by(id: @subject_id)
    raise PdfQuestionImport::Error, "Selecione uma prova e uma disciplina válidas." unless exam && subject

    imported, skipped = PdfQuestionImport.new(exam: exam, subject: subject, upload: params[:pdf], source: @source).call
    redirect_to admin_questions_path(status: "pending_review"),
                notice: "#{imported} questões importadas para revisão. #{skipped} números já cadastrados."
  rescue PdfQuestionImport::Error, ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique => error
    flash.now[:alert] = error.is_a?(PdfQuestionImport::Error) ? error.message : "Não foi possível salvar os itens. Verifique a prova e tente novamente."
    render :new, status: :unprocessable_entity
  end

  private

  def load_options
    @exams = Exam.order(year: :desc, name: :asc)
    @subjects = Subject.order(:name)
  end
end
