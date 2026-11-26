# Run using ruby bin/ci

CI.run do
  step "Setup", RbConfig.ruby, "bin/setup", "--skip-server"

  step "Style: Ruby", RbConfig.ruby, "bin/rubocop"

  step "Security: Gem audit", RbConfig.ruby, "bin/bundler-audit"
  if File.file?("bin/importmap") && File.file?("config/importmap.rb")
    step "Security: Importmap vulnerability audit", RbConfig.ruby, "bin/importmap", "audit"
  end
  step "Security: Brakeman code analysis", RbConfig.ruby, "bin/brakeman",
    "--quiet", "--no-pager", "--exit-on-warn", "--exit-on-error"
  step "Tests: Rails", RbConfig.ruby, "bin/rails", "test"
  step "Tests: Seeds", RbConfig.ruby, "bin/rails", "db:seed:replant", "RAILS_ENV=test"

  # Optional: Run system tests
  # step "Tests: System", "bin/rails test:system"

  # Optional: set a green GitHub commit status to unblock PR merge.
  # Requires the `gh` CLI and `gh extension install basecamp/gh-signoff`.
  # if success?
  #   step "Signoff: All systems go. Ready for merge and deploy.", "gh signoff"
  # else
  #   failure "Signoff: CI failed. Do not merge or deploy.", "Fix the issues and try again."
  # end
end
