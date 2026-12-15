module ExamImports
  class DocumentExtractor
    class Error < StandardError; end

    DOCUMENTS = %i[
      notice_pdf
      exam_pdf
      answer_key_pdf
    ].freeze

    def initialize(exam_import, extractor: PdfExtractor)
      @exam_import = exam_import
      @extractor = extractor
    end

    def call
      DOCUMENTS.each_with_object({}) do |name, results|
        attachment = @exam_import.public_send(name)

        unless attachment.attached?
          raise Error, "Documento ausente: #{name}."
        end

        if attachment.byte_size > PdfValidator::MAX_FILE_SIZE
          raise Error, "Documento excede o limite: #{name}."
        end

        begin
          attachment.open do |file|
            result = @extractor.new(file.path).call

            results[name] = result.merge(
              filename: attachment.filename.to_s
            )
          end

        rescue PdfExtractor::Error => error
          raise Error, "#{name}: #{error.message}"

        rescue ActiveStorage::FileNotFoundError,
               ActiveStorage::IntegrityError
          raise Error, "Falha de integridade ou acesso: #{name}."
        end
      end
    end
  end
end
