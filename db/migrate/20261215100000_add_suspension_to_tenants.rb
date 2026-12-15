class AddSuspensionToTenants < ActiveRecord::Migration[8.1]
  def change
    add_column :tenants, :suspended_at, :datetime
    add_reference :tenants, :suspended_by, foreign_key: { to_table: :operators }, index: false

    # 停止の操作ができる前に停止中にした行は、いつ止めたかが分からないので、最後に更新した日時で代える
    reversible do |dir|
      dir.up { execute "UPDATE tenants SET suspended_at = updated_at WHERE status = 'suspended'" }
    end
  end
end
