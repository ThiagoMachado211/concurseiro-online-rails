class CreateExamImports < ActiveRecord::Migration[8.1]
  def change
    create_table :exam_imports do |t|
      t.references :exam, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.string :status, null: false, default: "received"
      t.string :classification_method, null: false, default: "ai"
      t.integer :progress, null: false, default: 0
      t.integer :questions_found, null: false, default: 0
      t.integer :questions_imported, null: false, default: 0
      t.integer :questions_skipped, null: false, default: 0
      t.integer :input_tokens, null: false, default: 0
      t.integer :output_tokens, null: false, default: 0
      t.text :error_message
      t.jsonb :processing_report, null: false, default: {}
      t.datetime :started_at
      t.datetime :finished_at
      t.timestamps
    end

    add_index :exam_imports, :status

    add_reference :questions, :exam_import,
                  foreign_key: true, null: true
  end
end