require 'test_helper'
module ExamImports
  class InterpretationReviewTest < ActiveSupport::TestCase
    test 'contexts remove block heading and preserve question associations' do
      result = InterpretationReview.contexts([{number: 1, source_page: 1, context_candidate: "BLOCO I\nShared text"}, {number: 2, source_page: 1, context_candidate: 'Shared text'}], source_file: 'exam.pdf')
      assert_equal 1, result[:contexts].size
      assert_equal [1,2], result[:contexts].first[:question_numbers]
      assert_equal 'Shared text', result[:contexts].first[:text]
    end
    test 'syllabus excludes terminal administrative signature' do
      layout = "24.2 CONHECIMENTOS\nBLOCO I\nDIREITOS HUMANOS: 1 Direitos fundamentais.\nJOAO DA SILVA\nDIRETOR-GERAL DA INSTITUICAO\n"
      result = InterpretationReview.syllabus([{layout_text: layout}])
      assert_equal 'Direitos fundamentais', result[:subjects].first[:topics].first[:name]
    end

    test 'syllabus identifies hierarchy' do
      result = InterpretationReview.syllabus([{layout_text: "24.2 CONHECIMENTOS\nBLOCO I\nFÍSICA: 1 Energia. 1.1 Trabalho.\nANEXO I\n"}])
      assert_equal 'FÍSICA', result[:subjects].first[:name]
      assert_equal '1', result[:subjects].first[:topics].last[:parent_code]
    end
    test 'graphics association remains page only' do
      result = InterpretationReview.page_assets([{number: 1, source_page: 2}], [], [{page: 2, filename: 'page.png'}])
      assert_equal [1], result.first[:question_numbers]
      assert_equal 'page_only', result.first[:association]
      assert result.first[:review_required]
    end
  end
end