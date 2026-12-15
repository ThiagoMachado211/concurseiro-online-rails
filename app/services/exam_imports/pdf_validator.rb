require "digest"

module ExamImports
  class PdfValidator
    class Error < StandardError; end

    MAX_FILE_SIZE = 30 * 1024 * 1024
    MAX_PAGES = 500

    def initialize(path, runner: CommandRunner)
      @path = File.expand_path(path)
      @runner = runner
    end

    def call
      validate_file!

      info = @runner.call("pdfinfo", @path)

      pages = info[/^Pages:\s+(\d+)/i, 1].to_i
      encrypted = info[/^Encrypted:\s+(\S+)/i, 1]

      unless pages.between?(1, MAX_PAGES)
        raise Error, "Quantidade de paginas invalida."
      end

      unless encrypted&.casecmp?("no")
        raise Error, "PDF criptografado ou criptografia indeterminada."
      end

      {
        byte_size: File.size(@path),
        sha256: Digest::SHA256.file(@path).hexdigest,
        page_count: pages,
        encrypted: false,
        pdf_version: info[/^PDF version:\s+(.+)$/i, 1]&.strip
      }

    rescue CommandRunner::Error => error
      raise Error, error.message
    end

    private

    def validate_file!
      unless File.file?(@path)
        raise Error, "Arquivo PDF nao encontrado."
      end

      unless File.size(@path).between?(5, MAX_FILE_SIZE)
        raise Error, "Tamanho do PDF invalido."
      end

      unless File.binread(@path, 5) == "%PDF-"
        raise Error, "Assinatura PDF invalida."
      end
    end
  end
end
