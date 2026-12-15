require "test_helper"
require "tempfile"

module ExamImports
  class PdfValidatorTest < ActiveSupport::TestCase
    class FakeRunner
      def self.call(*)
        "Pages: 2\nEncrypted: no\nPDF version: 1.7\n"
      end
    end

    test "validates metadata and checksum" do
      Tempfile.create(["valid", ".pdf"]) do |file|
        file.binmode
        file.write("%PDF-1.7\n")
        file.flush

        result = PdfValidator.new(
          file.path, runner: FakeRunner
        ).call

        assert_equal 2, result[:page_count]
        assert_equal false, result[:encrypted]
        assert_equal 64, result[:sha256].length
        assert_equal File.size(file.path), result[:byte_size]
      end
    end

    test "rejects invalid PDF signature" do
      Tempfile.create(["invalid", ".pdf"]) do |file|
        file.write("invalid content")
        file.flush

        assert_raises(PdfValidator::Error) do
          PdfValidator.new(file.path, runner: FakeRunner).call
        end
      end
    end

    test "rejects missing files" do
      Dir.mktmpdir do |directory|
        assert_raises(PdfValidator::Error) do
          PdfValidator.new(
            File.join(directory, "missing.pdf")
          ).call
        end
      end
    end
  end
end
