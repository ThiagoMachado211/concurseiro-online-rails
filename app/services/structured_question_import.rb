require "csv"
require "digest"

# Structured CSV for reviewed C/E items. No AI, PDF parsing, or automatic publication.
class StructuredQuestionImport
  class Error < StandardError; end
  MAX_BYTES = 2 * 1024 * 1024
  MAX_ROWS = 300
  REQUIRED_HEADERS = %w[numero disciplina assunto enunciado gabarito anulada desatualizada fonte].freeze
  OPTIONAL_HEADERS = %w[texto_apoio].freeze

  def initialize(exam:, content:)
    @exam = exam
    @content = content
  end

  def call(import: false)
    rows = parse_rows
    if import
      @exam.with_lock { process(rows, import: true) }
    else
      process(rows, import: false)
    end
  rescue CSV::MalformedCSVError
    raise Error, "CSV inválido. Confira separador, aspas e quebras de linha."
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
    raise Error, "Não foi possível salvar o lote. Nenhuma nova questão foi importada."
  end

  private

  def parse_rows
    if !@content.is_a?(String) || @content.bytesize.zero? || @content.bytesize > MAX_BYTES
      raise Error, "Selecione um CSV de até 2 MB."
    end

    text = @content.dup.force_encoding(Encoding::UTF_8)
    raise Error, "O CSV precisa estar em UTF-8." unless text.valid_encoding?
    raise Error, "O CSV contém caractere inválido." if text.include?("\0")
    text = text.delete_prefix("\uFEFF")
    table = CSV.parse(text, headers: true, col_sep: ";", skip_blanks: true)
    headers = table.headers
    unless headers && headers.uniq == headers &&
           (REQUIRED_HEADERS - headers).empty? &&
           (headers - REQUIRED_HEADERS - OPTIONAL_HEADERS).empty?
      raise Error, "Cabeçalho inválido. Utilize o modelo CSV disponibilizado."
    end
    if table.empty? || table.length > MAX_ROWS
      raise Error, "O lote deve ter entre 1 e #{MAX_ROWS} questões."
    end

    numbers = {}
    table.each_with_index.map do |row, index|
      line = index + 2
      # Detect columns beyond the declared header.
      raise Error, "Registro #{line}: quantidade de colunas inválida." unless row.headers == headers
      number_text = row["numero"].to_s.strip
      unless number_text.match?(/\A[1-9]\d{0,3}\z/)
        raise Error, "Registro #{line}: número da questão inválido."
      end
      number = number_text.to_i
      raise Error, "Registro #{line}: número #{number} repetido no arquivo." if numbers[number]
      numbers[number] = true

      subject = Subject.find_by(name: row["disciplina"].to_s.strip)
      raise Error, "Registro #{line}: disciplina não cadastrada." unless subject
      topic = resolve_topic(subject, row["assunto"].to_s.strip, line)
      statement = row["enunciado"].to_s.strip
      source = row["fonte"].to_s.strip
      context_text = row["texto_apoio"].to_s.strip.presence
      if statement.blank? || statement.length > 20_000 || source.blank? || source.length > 400 ||
         context_text.to_s.length > 30_000
        raise Error, "Registro #{line}: enunciado, fonte ou texto de apoio inválido."
      end
      annulled = flag(row["anulada"], line, "anulada")
      outdated = flag(row["desatualizada"], line, "desatualizada")
      answer = row["gabarito"].to_s.strip.upcase.presence
      unless annulled ? answer.nil? : %w[C E].include?(answer)
        raise Error, "Registro #{line}: gabarito deve ser C ou E; deixe vazio para anulada."
      end

      { number: number, subject: subject, topic: topic, statement: statement,
        source: source, correct_answer: answer, annulled: annulled,
        outdated: outdated, context_text: context_text }
    end
  end

  def flag(value, line, column)
    value = value.to_s.strip
    return false if value.empty? || value == "0"
    return true if value == "1"
    raise Error, "Registro #{line}: campo #{column} deve ser 0 ou 1."
  end

  def resolve_topic(subject, name, line)
    # A full path (Pai > Filho) can disambiguate equal names within a subject.
    parts = name.split(">", -1).map(&:strip)
    if name.blank? || parts.any?(&:blank?)
      raise Error, "Registro #{line}: assunto obrigatório."
    end
    if parts.length == 1
      matches = subject_topics(subject).where(name: parts.first).limit(2).to_a
      return matches.first if matches.one?
    else
      parent = nil
      parts.each do |part|
        matches = subject_topics(subject).where(name: part, parent_id: parent&.id).limit(2).to_a
        unless matches.one?
          parent = nil
          break
        end
        parent = matches.first
      end
      return parent if parent
    end
    raise Error, "Registro #{line}: assunto não encontrado ou ambíguo na disciplina. Use o caminho completo."
  end

  def subject_topics(subject)
    Topic.where(subject_id: subject.id)
  end

  def process(rows, import:)
    existing = @exam.questions.where(number: rows.map { |row| row[:number] })
                    .includes(:topics, :question_context).index_by(&:number)
    new_rows = []
    repeated = 0

    rows.each do |row|
      q = existing[row[:number]]
      if q
        unless same_item?(q, row)
          raise Error, "Item #{row[:number]} já existe com conteúdo ou classificação diferente. Nenhum registro foi sobrescrito."
        end
        repeated += 1
      else
        new_rows << row
      end
    end

    if import
      new_rows.each do |row|
        context = context_for(row[:context_text])
        @exam.questions.create!(
          number: row[:number], subject: row[:subject], topic_ids: [row[:topic].id],
          statement: row[:statement], source: row[:source], correct_answer: row[:correct_answer],
          annulled: row[:annulled], outdated: row[:outdated], question_context: context,
          modality: :true_false, difficulty: :not_defined, status: :pending_review
        )
      end
    end

    { total: rows.length, new_count: new_rows.length, repeated: repeated,
      annulled: rows.count { |row| row[:annulled] },
      outdated: rows.count { |row| row[:outdated] },
      sample: rows.first(5).map { |row| row.slice(:number, :statement, :correct_answer, :annulled, :outdated) } }
  end

  def context_for(text)
    return if text.nil?
    key = "manual-csv-#{@exam.id}-#{Digest::SHA256.hexdigest(text)}"
    context = QuestionContext.find_or_create_by!(external_id: key) { |c| c.body = text }
    raise Error, "Texto de apoio existente incompatível." unless context.body == text && context.parent_id.nil?
    context
  end

  def same_item?(question, row)
    question.true_false? && question.subject_id == row[:subject].id &&
      question.topics.map(&:id).sort == [row[:topic].id] &&
      question.statement == row[:statement] && question.source == row[:source] &&
      question.correct_answer.presence == row[:correct_answer] &&
      question.annulled? == row[:annulled] && question.outdated? == row[:outdated] &&
      question.question_context&.body == row[:context_text] &&
      question.question_context&.parent_id.nil?
  end
end
