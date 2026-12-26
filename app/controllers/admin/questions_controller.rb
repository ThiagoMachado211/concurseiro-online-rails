class Admin::QuestionsController < Admin::BaseController
  before_action :set_question, only: [:show, :edit, :update, :destroy]
  before_action :load_form_options, only: [:new, :create, :edit, :update]

  def index
    @exams = Exam.order(year: :desc, name: :asc)
    @subjects = Subject.order(:name)
    scope = Question.includes(:subject, :topics, exam: :exam_board).order(id: :desc)
    scope = scope.where(status: params[:status]) if Question.statuses.key?(params[:status])
    scope = scope.where(exam_id: params[:exam_id]) if params[:exam_id].present?
    scope = scope.where(subject_id: params[:subject_id]) if params[:subject_id].present?
    if params[:keyword].present?
      term = params[:keyword].strip
      pattern = "%#{ActiveRecord::Base.sanitize_sql_like(term)}%"
      scope = scope.where("questions.statement ILIKE :p OR ('Q' || lpad(questions.id::text, 6, '0')) ILIKE :p OR questions.id::text = :id", p: pattern, id: term)
    end
    scope = scope.where(annulled: true) if params[:annulled] == '1'
    scope = scope.where(outdated: true) if params[:outdated] == '1'
    %w[legal_review_required classification_review_required].each do |flag|
      scope = scope.where("pipeline_metadata @> ?::jsonb", {flag => true}.to_json) if params[flag] == '1'
    end
    if params[:images] == '1'
      scope = scope.where(<<~SQL)
        jsonb_typeof(pipeline_metadata->'embedded_images') = 'array' AND pipeline_metadata->'embedded_images' <> '[]'::jsonb
        OR question_context_id IN (
          WITH RECURSIVE image_contexts(id) AS (
            SELECT id FROM question_contexts WHERE jsonb_typeof(metadata->'embedded_images') = 'array' AND metadata->'embedded_images' <> '[]'::jsonb
            UNION SELECT c.id FROM question_contexts c JOIN image_contexts i ON c.parent_id = i.id
          ) SELECT id FROM image_contexts
        )
      SQL
    end
    @per_page = [25, 50, 100].include?(params[:per_page].to_i) ? params[:per_page].to_i : 25
    @total = scope.count
    @pages = [(@total.to_f / @per_page).ceil, 1].max
    @page = params[:page].to_i.clamp(1, @pages)
    @questions = scope.offset((@page - 1) * @per_page).limit(@per_page)
  end

  def publish_batch
    ids = Array(params[:question_ids]).map(&:to_s).select { |id| id.match?(/\A[1-9]\d*\z/) }.uniq
    unless params[:review_confirmed] == '1' && ids.any? && ids.size <= 100
      return redirect_to review_return_path, alert: 'Selecione até 100 questões e confirme a revisão.'
    end
    count = 0
    include_annulled = params[:include_annulled] == "1"
    Question.transaction do
      records = Question.where(id: ids).order(:id).lock.to_a
      raise ArgumentError unless records.size == ids.size &&
        records.all? { |q| q.review_batch_eligible?(include_annulled: include_annulled) }
      records.each do |q|
        q.register_manual_review(current_user)
        q.update!(status: :published)
        count += 1
      end
    end
    redirect_to review_return_path, notice: "#{count} questões publicadas."
  rescue ArgumentError, ActiveRecord::RecordInvalid
    redirect_to review_return_path, alert: 'Lote não publicado: há questões inelegíveis ou inválidas.'
  end

  def show
  end

  def new
    @question = Question.new(
      exam_id: params[:exam_id].presence,
      modality: :true_false,
      difficulty: :not_defined,
      status: :draft,
      annulled: false,
      outdated: false
    )

    build_missing_alternatives
  end

  def create
    @question = Question.new(question_params)

    if valid_admin_publication?(@question) && @question.save
      redirect_to admin_question_path(@question),
                  notice: "Questão criada com sucesso."
    else
      build_missing_alternatives
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    build_missing_alternatives
  end

  def update
    saved = false
    Question.transaction do
      @question.lock!
      @question.assign_attributes(question_params)
      if @question.will_save_change_to_statement? && @question.pipeline_metadata["statement_html"].present?
        metadata = @question.pipeline_metadata.dup
        metadata["original_statement_html"] ||= metadata.delete("statement_html")
        metadata.delete("statement_html")
        @question.pipeline_metadata = metadata
      end
      if valid_admin_publication?(@question) && @question.save
        saved = true
      else
        raise ActiveRecord::Rollback
      end
    end

    if saved
      redirect_to admin_question_path(@question),
                  notice: "Questão atualizada com sucesso."
    else
      build_missing_alternatives
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    if @question.attempts.exists?
      redirect_to admin_questions_path,
                  alert: "Esta questão já possui respostas e não pode ser excluída."
      return
    end

    @question.destroy!

    redirect_to admin_questions_path,
                notice: "Questão excluída com sucesso."
  end

  private

  def review_return_path
    exam_id = params[:review_exam_id].to_s
    if exam_id.match?(/\A[1-9]\d*\z/) && Exam.exists?(exam_id)
      admin_questions_path(status: "pending_review", exam_id: exam_id)
    else
      admin_questions_path(status: "pending_review")
    end
  end

  def valid_admin_publication?(question)
    # Topic classification is checked even for drafts, when subjects were supplied.
    if question.topics.any? { |topic| topic.subject_id != question.subject_id }
      question.errors.add(:base, "Selecione assuntos da disciplina informada.")
      return false
    end
    return true unless question.published?

    if params[:manual_review_confirmed] != "1"
      question.errors.add(:base, "Confirme a revisão do conteúdo, gabarito, classificação e direitos de uso para publicar.")
      return false
    end
    if question.outdated? || !question.review_answer_valid?
      question.errors.add(:base, "Questões desatualizadas ou sem gabarito/alternativas válidos não podem ser publicadas.")
      return false
    end
    question.register_manual_review(current_user)
    true
  end

  def set_question
    @question = Question.find(params[:id])
  end

  def load_form_options
    @exams = Exam
               .includes(:exam_board, :institution, :position)
               .order(year: :desc, name: :asc)

    @subjects = Subject.order(:name)
    @topics = Topic.includes(:subject).order(:name)
  end

  def question_params
    params.require(:question).permit(
      :exam_id,
      :subject_id,
      :number,
      :statement,
      :source,
      :modality,
      :difficulty,
      :correct_answer,
      :status,
      :annulled,
      :outdated,
      topic_ids: [],
      question_alternatives_attributes: [
        :id,
        :letter,
        :text,
        :_destroy
      ]
    )
  end

  def build_missing_alternatives
    existing_letters = @question.question_alternatives.map(&:letter)

    %w[A B C D E].each do |letter|
      next if existing_letters.include?(letter)

      @question.question_alternatives.build(letter: letter)
    end
  end
end
