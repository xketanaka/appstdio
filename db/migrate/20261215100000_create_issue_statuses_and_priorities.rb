class CreateIssueStatusesAndPriorities < ActiveRecord::Migration[8.1]
  def up
    create_table :issue_statuses do |t|
      t.references :tenant, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :name, null: false
      t.string :category, null: false
      t.string :description, null: false, default: ""
      t.integer :position, null: false
      t.boolean :used_by_new_projects, null: false, default: false
      t.timestamps
    end
    add_index :issue_statuses, [:tenant_id, :name], unique: true
    add_check_constraint :issue_statuses, "category IN ('open', 'in_progress', 'closed')", name: "issue_statuses_category_check"

    create_table :project_statuses do |t|
      t.references :tenant, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :project, null: false, foreign_key: { on_delete: :cascade }, index: false
      # プロジェクトが使っているステータスはプールから消せない
      t.references :issue_status, null: false, foreign_key: true
      t.integer :position, null: false
      t.boolean :initial, null: false, default: false
    end
    add_index :project_statuses, [:project_id, :issue_status_id], unique: true
    add_index :project_statuses, :project_id, unique: true, where: "initial", name: "index_project_statuses_on_initial_per_project"

    create_table :issue_priorities do |t|
      t.references :tenant, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :name, null: false
      t.integer :position, null: false
      t.boolean :used_by_new_projects, null: false, default: false
      # 新しいプロジェクトで既定にするもの
      t.boolean :selected_by_default, null: false, default: false
      t.timestamps
    end
    add_index :issue_priorities, [:tenant_id, :name], unique: true
    add_index :issue_priorities, :tenant_id, unique: true, where: "selected_by_default",
      name: "index_issue_priorities_on_default_per_tenant"

    create_table :project_priorities do |t|
      t.references :tenant, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :project, null: false, foreign_key: { on_delete: :cascade }, index: false
      # プロジェクトが使っている優先度はプールから消せない
      t.references :issue_priority, null: false, foreign_key: true
      t.integer :position, null: false
      t.boolean :selected_by_default, null: false, default: false
    end
    add_index :project_priorities, [:project_id, :issue_priority_id], unique: true
    add_index :project_priorities, :project_id, unique: true, where: "selected_by_default",
      name: "index_project_priorities_on_default_per_project"

    %w[issue_statuses project_statuses issue_priorities project_priorities].each do |table|
      execute <<~SQL
        ALTER TABLE #{table} ENABLE ROW LEVEL SECURITY;

        CREATE POLICY #{table}_select ON #{table}
          FOR SELECT TO appstdio_app
          USING (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid);

        CREATE POLICY #{table}_insert ON #{table}
          FOR INSERT TO appstdio_app
          WITH CHECK (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid);

        CREATE POLICY #{table}_update ON #{table}
          FOR UPDATE TO appstdio_app
          USING (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid)
          WITH CHECK (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid);

        CREATE POLICY #{table}_delete ON #{table}
          FOR DELETE TO appstdio_app
          USING (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid);
      SQL
    end

    # 今あるテナントに既定のステータス・優先度を入れ、今あるプロジェクトにはそのすべての一覧を入れる
    # （最初の未着手を初期ステータスに、通常を既定の優先度にする）
    statuses = [%w[not_started open], %w[in_progress in_progress], %w[resolved in_progress], %w[closed closed]]
    statuses.each.with_index(1) do |(key, category), position|
      execute <<~SQL
        INSERT INTO issue_statuses (tenant_id, name, category, position, used_by_new_projects, created_at, updated_at)
        SELECT id, #{quote(I18n.t("issue_statuses.defaults.#{key}"))}, '#{category}', #{position}, true, now(), now()
        FROM tenants
      SQL
    end
    priorities = %w[high normal low]
    priorities.each.with_index(1) do |key, position|
      execute <<~SQL
        INSERT INTO issue_priorities (tenant_id, name, position, used_by_new_projects, selected_by_default, created_at, updated_at)
        SELECT id, #{quote(I18n.t("issue_priorities.defaults.#{key}"))}, #{position}, true, #{key == "normal"}, now(), now()
        FROM tenants
      SQL
    end
    execute <<~SQL
      INSERT INTO project_statuses (tenant_id, project_id, issue_status_id, position, initial)
      SELECT projects.tenant_id, projects.id, issue_statuses.id, issue_statuses.position, issue_statuses.position = 1
      FROM projects JOIN issue_statuses ON issue_statuses.tenant_id = projects.tenant_id
    SQL
    execute <<~SQL
      INSERT INTO project_priorities (tenant_id, project_id, issue_priority_id, position, selected_by_default)
      SELECT projects.tenant_id, projects.id, issue_priorities.id, issue_priorities.position, issue_priorities.selected_by_default
      FROM projects JOIN issue_priorities ON issue_priorities.tenant_id = projects.tenant_id
    SQL
  end

  def down
    drop_table :project_priorities
    drop_table :project_statuses
    drop_table :issue_statuses
    drop_table :issue_priorities
  end

  private

  def quote(value)
    connection.quote(value)
  end
end
