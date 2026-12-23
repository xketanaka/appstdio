class CreateIssuesIssues < ActiveRecord::Migration[8.1]
  def up
    create_table :issues_issues do |t|
      t.references :tenant, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :project, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.integer :number, null: false
      t.string :title, null: false
      t.text :description, null: false, default: ""
      # 課題が使っているステータス・優先度は、移す先を選ばずには消せない
      t.references :status, null: false, foreign_key: { to_table: :issues_statuses }
      t.references :priority, null: false, foreign_key: { to_table: :issues_priorities }
      t.references :assignee, foreign_key: { to_table: :tenant_users }
      t.references :author, null: false, foreign_key: { to_table: :tenant_users }
      t.date :due_on
      t.jsonb :custom, null: false, default: {}
      t.timestamps
    end
    add_index :issues_issues, [:project_id, :number], unique: true
    add_index :issues_issues, :custom, using: :gin

    execute <<~SQL
      ALTER TABLE issues_issues ENABLE ROW LEVEL SECURITY;

      CREATE POLICY issues_issues_select ON issues_issues
        FOR SELECT TO appstdio_app
        USING (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid);

      CREATE POLICY issues_issues_insert ON issues_issues
        FOR INSERT TO appstdio_app
        WITH CHECK (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid);

      CREATE POLICY issues_issues_update ON issues_issues
        FOR UPDATE TO appstdio_app
        USING (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid)
        WITH CHECK (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid);

      CREATE POLICY issues_issues_delete ON issues_issues
        FOR DELETE TO appstdio_app
        USING (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid);
    SQL

    # 次に振る課題番号。課題を作るトランザクションでこの行をロックして進める
    add_column :projects, :next_issue_number, :integer, null: false, default: 1
    add_column :issues_settings, :author_can_delete, :boolean, null: false, default: true
  end

  def down
    remove_column :issues_settings, :author_can_delete
    remove_column :projects, :next_issue_number
    drop_table :issues_issues
  end
end
