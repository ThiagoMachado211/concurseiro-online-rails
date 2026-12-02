namespace :question_bank do
  desc 'Importa a base PRF auditada; por padrão simula e reverte'
  task import: :environment do
    puts JSON.pretty_generate(QuestionBankImporter.new(ENV.fetch('BANK_PATH'), dry_run: ENV['APPLY'] != '1').call)
  end
end
