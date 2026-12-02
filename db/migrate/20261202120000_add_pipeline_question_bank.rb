class AddPipelineQuestionBank < ActiveRecord::Migration[8.1]
  def change
    create_table :question_contexts do |t|
      t.string :external_id, null: false
      t.text :body, null: false
      t.text :body_html
      t.references :parent, foreign_key: { to_table: :question_contexts }
      t.jsonb :metadata, default: {}, null: false
      t.timestamps
    end
    add_index :question_contexts, :external_id, unique: true
    add_reference :questions, :question_context, foreign_key: true
    add_column :questions, :external_id, :string
    add_index :questions, :external_id, unique: true
    add_column :questions, :pipeline_metadata, :jsonb, default: {}, null: false
    add_column :exams, :pipeline_code, :string
    add_index :exams, :pipeline_code, unique: true
    add_column :topics, :official_codes, :jsonb, default: {}, null: false
  end
end
