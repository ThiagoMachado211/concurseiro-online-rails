require 'json'
require 'base64'
require 'pathname'
class QuestionBankImporter
  def initialize(path, dry_run: true)
    @path = Pathname.new(path).expand_path
    @dry_run = dry_run
  end
  def call
    taxonomy, contexts, questions = %w[taxonomy contexts questions].map { |f| JSON.parse(@path.join("#{f}.json").read(encoding: 'UTF-8')) }
    raise 'Quantidade inesperada' unless [taxonomy.size, contexts.size, questions.size] == [236, 31, 128]
    raise 'IDs duplicados' unless questions.map { |q| q.fetch('question_id') }.uniq.size == 128
    raise 'Anulações divergentes' unless questions.count { |q| q['annulled'] } == 11
    report = { dry_run: @dry_run, created: 0, existing: 0 }
    Question.transaction do
      institution = Institution.find_or_create_by!(name: 'Polícia Rodoviária Federal') { |r| r.acronym = 'PRF' }
      institution.lock!
      board = ExamBoard.find_or_create_by!(name: 'Centro Brasileiro de Pesquisa em Avaliação e Seleção e de Promoção de Eventos') { |r| r.acronym = 'CEBRASPE' }
      position = Position.find_or_create_by!(name: 'Policial Rodoviário Federal')
      subjects = {}; topics = {}; ctx = {}; exams = {}
      taxonomy.sort_by { |r| r.fetch('depth') }.each do |r|
        s = r.fetch('subject'); code = r.fetch('code')
        subject = subjects[s] ||= Subject.find_or_create_by!(name: s)
        parent = r['parent_code'] && topics.fetch([s, r['parent_code']])
        topic = Topic.find_or_create_by!(subject: subject, parent: parent, name: r.fetch('name'))
        topic.update!(official_codes: topic.official_codes.merge('PRF_2021' => code))
        topics[[s, code]] = topic
      end
      contexts.each do |r|
        id = r.fetch('context_id')
        ctx[id] = QuestionContext.find_or_create_by!(external_id: id) do |c|
          c.body = r.fetch('text'); c.body_html = r['html']; c.metadata = r.merge('embedded_images' => images(r))
        end
      end
      contexts.each do |r|
        c = ctx.fetch(r.fetch('context_id')); parent = r['parent_context_id'] && ctx.fetch(r['parent_context_id'])
        c.update!(parent: parent) if c.parent != parent
      end
      questions.each do |r|
        id = r.fetch('question_id'); s = r.fetch('subject'); code = r.fetch('exam_code')
        raise "Gabarito inválido: #{id}" unless r['annulled'] ? r['correct_answer'].nil? : %w[C E].include?(r['correct_answer'])
        exam = exams[code] ||= Exam.find_or_create_by!(pipeline_code: "PRF_2021_#{code}") do |e|
          e.assign_attributes(name: "PRF 2021 - Admissão - #{code}", year: 2021, exam_board: board, institution: institution, position: position, level: :higher_education)
        end
        topic_ids = ([r.fetch('topic_code')] + r.fetch('secondary_topics').map { |t| t.fetch('code') }).map { |t| topics.fetch([s,t]).id }.uniq
        q = Question.find_by(external_id: id)
        if q
          raise "Registro existente incompatível: #{id}" unless q.exam_id == exam.id && q.number == r.fetch('question_number')
          report[:existing] += 1
          next
        end
        q = Question.create!(external_id: id, exam: exam, subject: subjects.fetch(s), number: r.fetch('question_number'), statement: r.fetch('statement'), correct_answer: r['correct_answer'], annulled: r.fetch('annulled'), outdated: r['outdated'] == true, modality: :true_false, difficulty: :not_defined, status: :pending_review, source: "#{r.fetch('source_file')} - p. #{r.fetch('source_page')}", question_context: r['context_id'] && ctx.fetch(r['context_id']), pipeline_metadata: r.merge('embedded_images' => images(r)))
        topic_ids.each { |tid| QuestionTopic.create!(question: q, topic_id: tid) }
        report[:created] += 1
      end
      report.merge!(subjects: subjects.size, topics: topics.size, contexts: ctx.size, exams: exams.size, questions: questions.size)
      raise ActiveRecord::Rollback if @dry_run
    end
    report
  end
  private
  def images(record)
    Array(record['image_paths']).map do |name|
      raise 'Caminho de imagem inválido' unless name.match?(/\Aimages\/[a-zA-Z0-9_-]+\.png\z/)
      bytes = @path.join(name).binread
      raise 'PNG inválido' unless bytes.start_with?("\x89PNG\r\n\x1a\n".b)
      Base64.strict_encode64(bytes)
    end
  end
end
