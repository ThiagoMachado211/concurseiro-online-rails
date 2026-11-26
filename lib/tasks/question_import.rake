namespace :questions do
  desc "Importa as questões da PRF para revisão"
  task import_prf: :environment do
    puts "#{PrfQuestionImport.call} questões adicionadas para revisão."
  end
end
