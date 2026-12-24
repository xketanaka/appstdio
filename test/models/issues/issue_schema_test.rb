require "test_helper"

# 課題のテーブルの制約。バリデーションを迂回して DB の守りを確かめる
class Issues::IssueSchemaTest < ActiveSupport::TestCase
  setup do
    @tenant = Tenant.setup!(name: "テナントA")
    TenantContext.apply(tenant: @tenant)
    author = TenantUser.create!(tenant: @tenant, user: User.create!(email: "a@example.com", password: "password1234"),
      display_name: "作成者", role: :member, status: :active)
    @project = Project.build(tenant: @tenant).tap { assert it.save_with(name: "新製品開発", label_names: []) }
    @issue = Issues::Issue.build_in(@project, author:).tap { it.title = "1件目" }.tap { assert it.create_numbered }
  end

  teardown do
    TenantContext.clear
  end

  # DB に拒まれると、包まないとテストのトランザクションごと中断される
  def assert_rejected(error, &)
    assert_raises(error) { Issues::Issue.transaction(requires_new: true, &) }
  end

  test "番号はプロジェクトの中で重ならない" do
    assert_rejected(ActiveRecord::RecordNotUnique) do
      @issue.dup.save!(validate: false)
    end
  end

  test "課題が使っているステータス・優先度は、行を消せない" do
    assert_rejected(ActiveRecord::InvalidForeignKey) { @issue.status.delete }
    assert_rejected(ActiveRecord::InvalidForeignKey) { @issue.priority.delete }
  end
end
