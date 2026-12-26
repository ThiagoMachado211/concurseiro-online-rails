require 'minitest/autorun'
require_relative '../../../app/services/exam_imports/classification_pipeline' unless defined?(ExamImports::ClassificationPipeline)
class ClassificationPipelineTest < Minitest::Test
  def data
    {'syllabus'=>{'subjects'=>[{'name'=>'Portugues','topics'=>[{'code'=>'1','name'=>'Texto'}]}]},'documents'=>%w[a b].map { |f| {'file'=>f,'contexts'=>[],'questions'=>[{'source_file'=>f,'number'=>1,'statement'=>'Texto','alternatives'=>[],'annulled'=>false}]} }}
  end
  def fake(payload, topic='1:1')
    ids = JSON.parse(payload[:input]).fetch('questions').map { |q| q['id'] }
    {'status'=>'completed','usage'=>{'input_tokens'=>100,'output_tokens'=>50},'output'=>[{'content'=>[{'type'=>'output_text','text'=>JSON.generate({'items'=>ids.map { |id| {'id'=>id,'topic_id'=>topic,'legal_review'=>false,'reason'=>'Texto'} }})}]}]}
  end
  def test_classification
    p = ExamImports::ClassificationPipeline.new(transport: method(:fake))
    r = p.call(data)
    assert_equal %w[a:1 b:1], r[:classifications].map { |x| x['id'] }
    assert_equal 100, r[:usage][:input_tokens]
    assert r[:classifications].all? { |x| x['review_required'] }
    refute r[:ready_for_persistence]
  end
  def test_unknown_topic
    p = ExamImports::ClassificationPipeline.new(transport: ->(x) { fake(x,'invalid') })
    assert_raises(ExamImports::ClassificationPipeline::Error) { p.call(data) }
  end
  def test_budget
    p = ExamImports::ClassificationPipeline.new(budget: '0.000001', transport: ->(_) { flunk 'Network called' })
    assert_raises(ExamImports::ClassificationPipeline::Error) { p.call(data) }
  end
  def test_duplicate
    d = data; d['documents'] << d['documents'].first
    p = ExamImports::ClassificationPipeline.new(transport: ->(_) { flunk 'Network called' })
    assert_raises(ExamImports::ClassificationPipeline::Error) { p.call(d) }
  end
  def test_abstention
    p = ExamImports::ClassificationPipeline.new(transport: ->(x) { fake(x,nil) })
    assert_nil p.call(data)[:classifications].first['topic']
  end
end