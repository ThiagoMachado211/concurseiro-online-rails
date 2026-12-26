class Admin::StructuredQuestionImportsController < Admin::BaseController
  before_action :load_exams

  def new
    @exam_id = params[:exam_id]
  end

  def create
    @exam_id = params[:exam_id]
    exam = Exam.find_by(id: @exam_id)
    upload = params[:csv_file]
    unless exam && upload.is_a?(ActionDispatch::Http::UploadedFile) &&
           upload.size <= StructuredQuestionImport::MAX_BYTES
      raise StructuredQuestionImport::Error, "Selecione uma prova e um CSV de até 2 MB."
    end
    mode = params[:operation]
    unless %w[preview import].include?(mode)
      raise StructuredQuestionImport::Error, "Operação inválida."
    end
    if mode == "import" && params[:confirm_import] != "1"
      raise StructuredQuestionImport::Error, "Confirme o envio para revisão antes de importar."
    end
    upload.tempfile.rewind
    content = upload.tempfile.read(StructuredQuestionImport::MAX_BYTES + 1)
    @result = StructuredQuestionImport.new(exam: exam, content: content).call(import: mode == "import")
    if mode == "import"
      redirect_to admin_questions_path(exam_id: exam.id, status: "pending_review"),
                  notice: "#{@result[:new_count]} itens enviados para revisão; #{@result[:repeated]} já existentes e preservados."
    else
      render :new
    end
  rescue StructuredQuestionImport::Error => error
    flash.now[:alert] = error.message
    render :new, status: :unprocessable_entity
  end

  private

  def load_exams
    @exams = Exam.order(year: :desc, name: :asc)
  end
end
