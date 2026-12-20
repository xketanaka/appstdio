class CreateIssuesTables < ActiveRecord::Migration[8.1]
  def up
    create_table :issues_statuses do |t|
      t.references :tenant, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :name, null: false
      t.string :category, null: false
      t.string :description, null: false, default: ""
      t.integer :position, null: false
      t.boolean :used_by_new_projects, null: false, default: false
      t.timestamps
    end
    add_index :issues_statuses, [:tenant_id, :name], unique: true
    add_check_constraint :issues_statuses, "category IN ('open', 'in_progress', 'closed')", name: "issues_statuses_category_check"

    create_table :issues_project_statuses do |t|
      t.references :tenant, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :project, null: false, foreign_key: { on_delete: :cascade }, index: false
      # プロジェクトが使っているステータスはプールから消せない
      t.references :status, null: false, foreign_key: { to_table: :issues_statuses }
      t.integer :position, null: false
      t.boolean :initial, null: false, default: false
    end
    add_index :issues_project_statuses, [:project_id, :status_id], unique: true
    add_index :issues_project_statuses, :project_id, unique: true, where: "initial",
      name: "index_issues_project_statuses_on_initial_per_project"

    create_table :issues_priorities do |t|
      t.references :tenant, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :name, null: false
      t.integer :position, null: false
      t.boolean :used_by_new_projects, null: false, default: false
      # 新しいプロジェクトで既定にするもの
      t.boolean :selected_by_default, null: false, default: false
      t.timestamps
    end
    add_index :issues_priorities, [:tenant_id, :name], unique: true
    add_index :issues_priorities, :tenant_id, unique: true, where: "selected_by_default",
      name: "index_issues_priorities_on_default_per_tenant"

    create_table :issues_project_priorities do |t|
      t.references :tenant, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :project, null: false, foreign_key: { on_delete: :cascade }, index: false
      # プロジェクトが使っている優先度はプールから消せない
      t.references :priority, null: false, foreign_key: { to_table: :issues_priorities }
      t.integer :position, null: false
      t.boolean :selected_by_default, null: false, default: false
    end
    add_index :issues_project_priorities, [:project_id, :priority_id], unique: true
    add_index :issues_project_priorities, :project_id, unique: true, where: "selected_by_default",
      name: "index_issues_project_priorities_on_default_per_project"

    %w[issues_statuses issues_project_statuses issues_priorities issues_project_priorities].each do |table|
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
        INSERT INTO issues_statuses (tenant_id, name, category, position, used_by_new_projects, created_at, updated_at)
        SELECT id, #{quote(I18n.t("issue_statuses.defaults.#{key}"))}, '#{category}', #{position}, true, now(), now()
        FROM tenants
      SQL
    end
    priorities = %w[high normal low]
    priorities.each.with_index(1) do |key, position|
      execute <<~SQL
        INSERT INTO issues_priorities (tenant_id, name, position, used_by_new_projects, selected_by_default, created_at, updated_at)
        SELECT id, #{quote(I18n.t("issue_priorities.defaults.#{key}"))}, #{position}, true, #{key == "normal"}, now(), now()
        FROM tenants
      SQL
    end
    execute <<~SQL
      INSERT INTO issues_project_statuses (tenant_id, project_id, status_id, position, initial)
      SELECT projects.tenant_id, projects.id, issues_statuses.id, issues_statuses.position, issues_statuses.position = 1
      FROM projects JOIN issues_statuses ON issues_statuses.tenant_id = projects.tenant_id
    SQL
    execute <<~SQL
      INSERT INTO issues_project_priorities (tenant_id, project_id, priority_id, position, selected_by_default)
      SELECT projects.tenant_id, projects.id, issues_priorities.id, issues_priorities.position, issues_priorities.selected_by_default
      FROM projects JOIN issues_priorities ON issues_priorities.tenant_id = projects.tenant_id
    SQL
  end

  def down
    drop_table :issues_project_priorities
    drop_table :issues_project_statuses
    drop_table :issues_statuses
    drop_table :issues_priorities
  end

  private

  def quote(value)
    connection.quote(value)
  end
end
