require 'test_helper'
module ExamImports
  class DocumentInterpreterTest < ActiveSupport::TestCase
    def parse(text, modality = :true_false)
      DocumentInterpreter.answer_key([{number: 1, layout_text: text}], modality: modality)
    end
    test 'paired rows preserve annulments and ignore paired padding' do
      result = parse("Item 9 10 0\nGabarito C X 0\n")
      assert_equal [9,10], result.keys
      assert_equal 'C', result[9][:answer]
      assert_nil result[10][:answer]
      assert result[10][:annulled]
    end
    test 'multiple choice requires explicit modality' do
      assert_equal 'A', parse("Item 1\nGabarito A", :multiple_choice)[1][:answer]
      assert_raises(DocumentInterpreter::Error) { parse("Item 1\nGabarito A") }
    end
    test 'reject mismatched rows and duplicate numbers' do
      assert_raises(DocumentInterpreter::Error) { parse("Item 1 2\nGabarito C") }
      assert_raises(DocumentInterpreter::Error) { parse("Item 1 1\nGabarito C E") }
      assert_raises(DocumentInterpreter::Error) { parse("Item 0\nGabarito C") }
    end
    test 'coordinate reading merges split item number and statement' do
      xml = '<doc><page width="600" height="800"><line xMin="28" yMin="51" xMax="35"><word xMin="28" yMin="51" xMax="35">1</word></line><line xMin="46" yMin="50" xMax="90"><word xMin="46" yMin="50" xMax="90">Statement.</word></line></page></doc>'
      pages = DocumentInterpreter.coordinate_pages(xml)
      items = DocumentInterpreter.questions(pages, answers: parse("Item 1\nGabarito C"), modality: :true_false, columns: 1)
      assert_equal 'Statement.', items.first[:statement]
      assert items.first[:review_required]
    end
    test 'notice retains source section for review' do
      result = DocumentInterpreter.notice([{layout_text: "24 DOS OBJETOS DE AVALIAÇÃO\n24.2 CONHECIMENTOS"}])
      assert_equal '24 DOS OBJETOS DE AVALIAÇÃO', result[:heading]
      assert result[:review_required]
    end
  end
end