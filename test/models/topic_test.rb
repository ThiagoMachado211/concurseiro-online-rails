require "test_helper"

class TopicTest < ActiveSupport::TestCase
  test "a topic cannot be its own parent" do
    topic = topics(:one)
    topic.parent = topic

    assert_not topic.valid?
    assert_includes topic.errors[:parent], "não pode criar um ciclo na hierarquia"
  end

  test "a topic cannot have a descendant as its parent" do
    topic = topics(:one)
    child = topic.children.create!(name: "Subassunto", subject: topic.subject)
    topic.parent = child

    assert_not topic.valid?
    assert_includes topic.errors[:parent], "não pode criar um ciclo na hierarquia"
  end
end
