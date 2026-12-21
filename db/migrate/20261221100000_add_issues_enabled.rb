class AddIssuesEnabled < ActiveRecord::Migration[8.1]
  def up
    create_table :issues_settings do |t|
      t.references :tenant, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.boolean :enabled, null: false, default: true
      t.timestamps
    end

    execute <<~SQL
      ALTER TABLE issues_settings ENABLE ROW LEVEL SECURITY;

      CREATE POLICY issues_settings_select ON issues_settings
        FOR SELECT TO appstdio_app
        USING (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid);

      CREATE POLICY issues_settings_insert ON issues_settings
        FOR INSERT TO appstdio_app
        WITH CHECK (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid);

      CREATE POLICY issues_settings_update ON issues_settings
        FOR UPDATE TO appstdio_app
        USING (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid)
        WITH CHECK (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid);

      CREATE POLICY issues_settings_delete ON issues_settings
        FOR DELETE TO appstdio_app
        USING (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid);

      INSERT INTO issues_settings (tenant_id, created_at, updated_at) SELECT id, now(), now() FROM tenants;
    SQL

    add_column :projects, :issues_enabled, :boolean, null: false, default: true
  end

  def down
    remove_column :projects, :issues_enabled
    drop_table :issues_settings
  end
end
