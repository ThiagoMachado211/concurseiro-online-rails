require "test_helper"
require "tempfile"

module ExamImports
  class PdfExtractorTest < ActiveSupport::TestCase
    class FakeRunner
      def self.call(command, *arguments)
        case command
        when "pdfinfo"
          "Pages: 2\nEncrypted: no\nPDF version: 1.7\n"
        when "pdftotext"
          if arguments.include?("-bbox-layout")
            "<html><body></body></html>"
          else
            "This page contains enough text for extraction.\f\f"
          end
        when "pdfimages"
          "2 0 image 100 200 rgb 3 8 image no\n"
        end
      end
    end

    test "preserves pages and identifies low text" do
      Tempfile.create(["sample", ".pdf"]) do |file|
        file.write("%PDF-1.7\n")
        file.flush

        result = PdfExtractor.new(
          file.path, runner: FakeRunner
        ).call

        assert_equal 2, result[:page_count]
        assert_equal 2, result[:pages].size
        assert_equal [2], result[:low_text_pages]
        assert result[:possible_ocr_required]
        assert_equal 1, result[:pages].last[:image_count]
        assert_equal 100, result[:images].first[:width]
        assert_includes result[:coordinates_xml], "<html>"
      end
    end
  end
end
