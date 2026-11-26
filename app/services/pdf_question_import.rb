require "tempfile"

class PdfQuestionImport
  class Error < StandardError; end

  MAX_UPLOAD_SIZE = 8.megabytes
  MAX_TEXT_SIZE = 8.megabytes
  HEADING = /^[ \t]*(?:QUESTÃO|ITEM)[ \t]+(\d{1,3})[ \t]*[-–.:]?[ \t]*\r?$/i

  def initialize(exam:, subject:, upload:, source:)
    @exam = exam
    @subject = subject
    @upload = upload
    @source = source.to_s.strip.presence
  end

  def call
    raise Error, "Selecione um PDF de até 8 MB." unless valid_upload?
    raise Error, "A fonte pode ter até 400 caracteres." if @source.to_s.length > 400

    candidates = extract_candidates(extract_text.tr("\f", "\n"))
    raise Error, "Nenhum item com enunciado foi encontrado no PDF." if candidates.empty?

    @exam.with_lock do
      existing_numbers = @exam.questions.where(number: candidates.keys).pluck(:number)
      new_candidates = candidates.except(*existing_numbers)

      new_candidates.each do |number, statement|
        @exam.questions.create!(
          subject: @subject, number: number, statement: statement, source: @source,
          modality: :true_false, status: :pending_review
        )
      end

      [new_candidates.size, existing_numbers.size]
    end
  end

  private

  def valid_upload?
    @upload.is_a?(ActionDispatch::Http::UploadedFile) &&
      @upload.size <= MAX_UPLOAD_SIZE &&
      File.binread(@upload.path, 5) == "%PDF-"
  end

  def extract_text
    Tempfile.create("question-import") do |output|
      output.close
      pid = Process.spawn("pdftotext", "-layout", "-enc", "UTF-8", @upload.path, output.path,
                          out: File::NULL, err: File::NULL)
      extraction = Process.detach(pid)
      unless extraction.join(20)
        stop_extraction(pid, extraction)
        raise Error, "A extração do PDF excedeu o tempo permitido."
      end

      raise Error, "Não foi possível ler o texto do PDF." unless extraction.value.success?
      raise Error, "O texto extraído excede o limite de 8 MB." if File.size(output.path) > MAX_TEXT_SIZE

      File.read(output.path, encoding: "UTF-8").scrub
    rescue Errno::ENOENT
      raise Error, "O utilitário pdftotext não está disponível no servidor."
    end
  end

  def stop_extraction(pid, extraction)
    Process.kill("KILL", pid)
  rescue Errno::ESRCH
    # O processo encerrou ao atingir o limite.
  ensure
    extraction.join
  end

  def extract_candidates(text)
    matches = []
    text.scan(HEADING) { matches << Regexp.last_match }
    matches.each_with_index.with_object({}) do |(match, index), candidates|
      next_heading = matches[index + 1]
      statement = text[match.end(0)...(next_heading&.begin(0) || text.length)].strip
      next unless statement.length.between?(20, 6000)

      number = match[1].to_i
      raise Error, "O item #{number} aparece mais de uma vez. Separe os cadernos em PDFs individuais." if candidates.key?(number)

      candidates[number] = statement
    end
  end
end
