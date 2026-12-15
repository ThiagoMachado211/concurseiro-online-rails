require "test_helper"
require "tempfile"

module ExamImports
  class DocumentExtractorTest < ActiveSupport::TestCase
    class FakeAttachment
      def attached?
        true
      end

      def byte_size
        100
      end

      def filename
        "sample.pdf"
      end

      def open
        Tempfile.create(["sample", ".pdf"]) do |file|
          yield file
        end
      end
    end

    class FakeExtractor
      def initialize(path)
        @path = path
      end

      def call
        { page_count: 1 }
      end
    end

    test "extracts the three documents" do
      attachment = FakeAttachment.new

      exam_import = Struct.new(
        :notice_pdf, :exam_pdf, :answer_key_pdf
      ).new(attachment, attachment, attachment)

      result = DocumentExtractor.new(
        exam_import, extractor: FakeExtractor
      ).call

      assert_equal 3, result.size
      assert_equal 1, result[:notice_pdf][:page_count]
      assert_equal "sample.pdf", result[:exam_pdf][:filename]
    end
  end
end
