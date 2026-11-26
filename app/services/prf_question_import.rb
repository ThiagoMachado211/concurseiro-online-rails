require "json"

class PrfQuestionImport
  def self.call
    records = JSON.parse(Rails.root.join("db/questoes_prf.json").read)

    Question.transaction do
      institution = Institution.find_or_create_by!(name: "Polícia Rodoviária Federal") do |record|
        record.acronym = "PRF"
      end
      institution.lock!
      position = Position.find_or_create_by!(name: "Policial Rodoviário Federal")
      imported = 0

      records.group_by { |record| record.values_at("ano", "banca") }.each do |(year, board_name), questions|
        board = find_board(board_name)
        # O arquivo reinicia a numeração dentro do mesmo ano e não identifica os cadernos.
        lots = questions.slice_when { |previous, current| current.fetch("numero") <= previous.fetch("numero") }
        lots.with_index(1) do |lot, index|
          exam = Exam.find_or_create_by!(
            name: "PRF - #{year} - Lote do JSON #{index}",
            year: year, exam_board: board, institution: institution, position: position
          )
          lot.each do |record|
            next if exam.questions.exists?(number: record.fetch("numero"))

            answer = record.fetch("gabarito")
            raise ArgumentError, "Gabarito inválido no arquivo PRF" unless %w[C E].include?(answer)

            exam.questions.create!(
              number: record.fetch("numero"),
              subject: Subject.find_or_create_by!(name: record.fetch("disciplina")),
              statement: record.fetch("enunciado"),
              correct_answer: answer, modality: :true_false, status: :pending_review,
              source: "questoes_prf.json"
            )
            imported += 1
          end
        end
      end

      imported
    end
  end

  def self.find_board(name)
    return ExamBoard.find_or_create_by!(name: name) unless name == "Cebraspe"

    ExamBoard.find_or_create_by!(name: "Centro Brasileiro de Pesquisa em Avaliação e Seleção e de Promoção de Eventos") do |board|
      board.acronym = "CEBRASPE"
    end
  end
  private_class_method :find_board
end
