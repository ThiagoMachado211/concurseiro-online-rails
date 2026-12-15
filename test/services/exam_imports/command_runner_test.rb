require "test_helper"

module ExamImports
  class CommandRunnerTest < ActiveSupport::TestCase
    test "rejects unauthorized commands" do
      assert_raises(CommandRunner::Error) do
        CommandRunner.call("ruby", "--version")
      end
    end

    test "reads permitted command output" do
      output = CommandRunner.call("pdfinfo", "-h")

      assert_kind_of String, output
    rescue CommandRunner::Error => error
      # Some Poppler versions return a nonzero code for help.
      assert_match(/pdfinfo falhou/, error.message)
    end
  end
end
