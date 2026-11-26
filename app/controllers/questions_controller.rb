class QuestionsController < ApplicationController
  EXAM_FILTERS = %i[exam_board_id institution_id year position_id level].freeze
  QUESTION_FILTERS = %i[subject_id modality difficulty].freeze
  FILTERS = %i[keyword topic_id exclude_annulled exclude_outdated].concat(EXAM_FILTERS, QUESTION_FILTERS).freeze

  before_action :authenticate_user!

  def index
    @filters = question_filters(request.query_parameters, :answered)
    @questions = Question
                   .published
                   .includes(:subject, :topics, :question_alternatives, exam: [ :exam_board, :institution, :position ])

    if @filters[:keyword].present?
      term = "%#{ActiveRecord::Base.sanitize_sql_like(@filters[:keyword])}%"
      @questions = @questions.where("questions.statement ILIKE ?", term)
    end

    question_attributes = @filters.slice(*QUESTION_FILTERS).compact_blank
    @questions = @questions.where(question_attributes) if question_attributes.present?

    if @filters[:topic_id].present?
      @questions = @questions
                     .joins(:question_topics)
                     .where(question_topics: { topic_id: @filters[:topic_id] })
    end

    exam_attributes = @filters.slice(*EXAM_FILTERS).compact_blank
    @questions = @questions.joins(:exam).where(exams: exam_attributes) if exam_attributes.present?

    @questions = @questions.where(annulled: false) if @filters[:exclude_annulled] == "1"
    @questions = @questions.where(outdated: false) if @filters[:exclude_outdated] == "1"

    @questions = @questions.distinct.order(created_at: :desc)

    @daily_answer_limit = current_user.daily_answer_limit
    attempts = current_user.attempts
    if @daily_answer_limit
      attempts = attempts.on_study_day
      @remaining_answers = [@daily_answer_limit - attempts.count, 0].max
    end

    @answered_question_id = @filters[:answered].to_i
    if @answered_question_id.positive?
      @last_attempt = attempts.where(question_id: @answered_question_id)
                                  .order(created_at: :desc, id: :desc)
                                  .first
    end

    load_filter_options
  end

  def answer
    @question = Question.published.find(params[:id])

    answer = params[:answer].to_s.upcase.strip

    unless valid_answer?(@question, answer)
      redirect_back(
        fallback_location: questions_path,
        allow_other_host: false,
        alert: "Selecione uma resposta válida."
      )
      return
    end

    correct =
      !@question.annulled? &&
      answer == @question.correct_answer.to_s.upcase.strip

    filters = question_filters(request.query_parameters).merge(question_filters(request.request_parameters))
    attempt = record_answer(@question, answer, correct)

    if attempt
      redirect_to questions_path(filters.merge(answered: @question.id))
    else
      redirect_to questions_path(filters),
                  alert: "Você atingiu o limite de #{User::FREE_DAILY_ANSWER_LIMIT} respostas de hoje. Novas respostas ficam disponíveis à meia-noite, no horário de Brasília."
    end
  end

  private

  def record_answer(question, answer, correct)
    current_user.with_lock do
      now = Time.current
      limit = current_user.daily_answer_limit
      if limit && current_user.attempts.on_study_day(now).count >= limit
        next
      end

      current_user.attempts.create!(question: question, answer: answer, correct: correct, created_at: now)
    end
  end

  def load_filter_options
    published = Question.published
    exams = Exam.where(id: published.select(:exam_id))
    topics = QuestionTopic.where(question_id: published.select(:id))

    @filter_options = {
      subject_id: ["Disciplina", Subject.where(id: published.select(:subject_id)).order(:name).pluck(:name, :id)],
      topic_id: ["Assunto", Topic.where(id: topics.select(:topic_id)).order(:name).pluck(:name, :id)],
      exam_board_id: ["Banca", ExamBoard.where(id: exams.select(:exam_board_id)).order(:name).pluck(:name, :id)],
      institution_id: ["Instituição", Institution.where(id: exams.select(:institution_id)).order(:name).pluck(:name, :id)],
      year: ["Ano", exams.distinct.order(year: :desc).pluck(:year)],
      position_id: ["Cargo", Position.where(id: exams.select(:position_id)).order(:name).pluck(:name, :id)],
      level: ["Nível", available_options(exams, :level, {
        "Não informado" => "not_informed", "Fundamental" => "elementary", "Médio" => "high_school",
        "Técnico" => "technical", "Superior" => "higher_education"
      })],
      modality: ["Modalidade", available_options(published, :modality, {
        "Múltipla escolha" => "multiple_choice", "Certo / Errado" => "true_false"
      })],
      difficulty: ["Dificuldade", available_options(published, :difficulty, {
        "Não definida" => "not_defined", "Fácil" => "easy", "Média" => "medium", "Difícil" => "hard"
      })]
    }.reject { |_, (_, options)| options.empty? }

    @exclusion_filters = {}
    @exclusion_filters[:exclude_annulled] = "Excluir anuladas" if published.exists?(annulled: true)
    @exclusion_filters[:exclude_outdated] = "Excluir desatualizadas" if published.exists?(outdated: true)
  end

  def available_options(scope, attribute, labels)
    values = scope.distinct.pluck(attribute)
    labels.select { |_, value| values.include?(value) }.to_a
  end

  def question_filters(parameters, *extra_keys)
    keys = FILTERS + extra_keys
    ActionController::Parameters.new(parameters).slice(*keys).permit(*keys).to_h
  end

  def valid_answer?(question, answer)
    if question.true_false?
      %w[C E].include?(answer)
    else
      question.question_alternatives.exists?(letter: answer)
    end
  end
end
