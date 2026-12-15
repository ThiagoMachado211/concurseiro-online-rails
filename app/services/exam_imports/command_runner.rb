require "open3"
require "timeout"

module ExamImports
  class CommandRunner
    class Error < StandardError; end

    MAX_OUTPUT = 16 * 1024 * 1024
    MAX_ERROR = 64 * 1024
    DEFAULT_TIMEOUT = 60

    ALLOWED_COMMANDS = %w[
      pdfinfo pdftotext pdfimages
    ].freeze

    def self.call(command, *arguments, timeout: DEFAULT_TIMEOUT)
      new.call(command, *arguments, timeout: timeout)
    end

    def call(command, *arguments, timeout: DEFAULT_TIMEOUT)
      unless ALLOWED_COMMANDS.include?(command)
        raise Error, "Comando nao permitido."
      end

      Open3.popen3(command, *arguments.map(&:to_s)) do |stdin, stdout, stderr, process|
        stdin.close
        stdout.binmode
        stderr.binmode

        readers = []

        begin
          readers << Thread.new { read_limited(stdout, MAX_OUTPUT) }
          readers << Thread.new { read_limited(stderr, MAX_ERROR) }

          readers.each { |reader| reader.report_on_exception = false }

          output = nil
          error_output = nil
          status = nil

          Timeout.timeout(timeout) do
            loop do
              readers.each { |reader| reader.value unless reader.alive? }
              break if readers.none?(&:alive?) && !process.alive?

              sleep 0.02
            end

            output, error_output = readers.map(&:value)
            status = process.value
          end

          unless status.success?
            raise Error, "#{command} falhou (codigo #{status.exitstatus})."
          end

          output.force_encoding(Encoding::UTF_8).scrub

        rescue Timeout::Error
          raise Error, "#{command} excedeu o tempo permitido."

        ensure
          if process.alive?
            begin
              Process.kill("KILL", process.pid)
            rescue Errno::ESRCH
              # Processo ja encerrado.
            end
          end

          readers.each do |reader|
            reader.kill if reader.alive?
            reader.join
          end

          process.join
        end
      end

    rescue Errno::ENOENT
      raise Error, "Utilitario #{command} nao encontrado."
    end

    private

    def read_limited(io, limit)
      result = String.new(encoding: Encoding::BINARY)

      while (chunk = io.read(16_384))
        if result.bytesize + chunk.bytesize > limit
          raise Error, "Saida do comando excedeu o limite permitido."
        end

        result << chunk
      end

      result
    end
  end
end
