require "test_helper"

# グループ管理の結合テストの共通の準備
class ManagementGroupsIntegrationTest < ActionDispatch::IntegrationTest
  # 全社 > 営業本部 > 第一営業部・第二営業部、全社 > 開発本部 > 開発部。
  # 全社の下の旧企画部は利用停止中
  setup do
    @tenant = Tenant.setup!(name: "テナントA")
    @admin_member = admin = create_member(@tenant, email: "admin@example.com", display_name: "管理者さん", role: :admin)
    @admin = admin.user
    @people = people = { "佐藤" => "sato", "山田" => "yamada", "田中" => "tanaka", "鈴木" => "suzuki", "高橋" => "takahashi" }
      .to_h do |name, account|
      [name, create_member(@tenant, email: "#{account}@example.com", display_name: "#{name}さん", role: :member)]
    end

    TenantContext.switch(tenant: @tenant) do
      @everyone = Group.everyone_of(@tenant)
      @company = Group.create!(tenant: @tenant, name: "全社")
      @sales = Group.create!(tenant: @tenant, parent: @company, name: "営業本部")
      @sales1 = Group.create!(tenant: @tenant, parent: @sales, name: "第一営業部")
      @sales2 = Group.create!(tenant: @tenant, parent: @sales, name: "第二営業部")
      @dev_hq = Group.create!(tenant: @tenant, parent: @company, name: "開発本部")
      @dev = Group.create!(tenant: @tenant, parent: @dev_hq, name: "開発部")
      @planning = Group.create!(tenant: @tenant, parent: @company, name: "旧企画部")
      @planning.update!(suspended_at: Time.current, suspended_by: admin, suspended_path: ["全社"], suspension_root: @planning)

      GroupMember.create!(tenant: @tenant, group: @sales, tenant_user: people["山田"])
      GroupMember.create!(tenant: @tenant, group: @sales, tenant_user: people["佐藤"], role: :leader)
      GroupMember.create!(tenant: @tenant, group: @sales1, tenant_user: people["田中"])
      GroupMember.create!(tenant: @tenant, group: @sales1, tenant_user: people["鈴木"])
      GroupMember.create!(tenant: @tenant, group: @sales2, tenant_user: people["田中"])
      GroupMember.create!(tenant: @tenant, group: @sales2, tenant_user: people["高橋"])

      %w[営業 本部].each do |name|
        GroupLabeling.create!(tenant: @tenant, group: @sales, group_label: GroupLabel.find_or_create_by!(tenant: @tenant, name:))
      end
      GroupLabel.create!(tenant: @tenant, name: "プロジェクト")
    end
  end

  teardown do
    TenantContext.clear
  end

  private

  # 営業本部のグループ管理者
  def sato
    @people["佐藤"].user
  end
end
