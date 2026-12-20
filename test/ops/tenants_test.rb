require "test_helper"

# 通常の bin/rails test では動かない。bin/rails test:ops で実行する
class OpsTenantsTest < ActionDispatch::IntegrationTest
  setup do
    skip("運営者画面のテストは bin/rails test:ops で実行する") unless Rails.configuration.x.ops_console

    @operator = create_operator(email: "operator@example.com", display_name: "運用担当")
    @tenant = Tenant.setup!(name: "テナントA")
    create_member(@tenant, email: "member@example.com", display_name: "Aさん", role: :member)
  end

  teardown do
    TenantContext.clear
  end

  test "一覧から詳細を開き、確認してから停止し、停止した日時と運営者が残る。再開すると消える" do
    login_as_operator(@operator)
    get ops_tenants_path
    assert_select "#tenant-table a[href=?]", ops_tenant_path(@tenant), text: "テナントA"

    get ops_tenant_path(@tenant)
    assert_select "#tenant-header", text: /テナントA/
    assert_select "#tenant-detail dd", text: "1"
    assert_select "#suspension", 0
    assert_select "a#suspend-tenant[href=?]", confirm_suspend_ops_tenant_path(@tenant)

    get confirm_suspend_ops_tenant_path(@tenant)
    assert_select "#suspend-confirmation", text: /テナントA/
    post suspend_ops_tenant_path(@tenant)
    assert_redirected_to ops_tenant_path(@tenant)

    @tenant.reload
    assert_predicate @tenant, :suspended?
    assert_not_nil @tenant.suspended_at
    assert_equal @operator, @tenant.suspended_by
    follow_redirect!
    assert_select "#suspension", text: /運用担当/
    assert_select "#suspend-tenant", 0

    post resume_ops_tenant_path(@tenant)
    assert_redirected_to ops_tenant_path(@tenant)
    @tenant.reload
    assert_predicate @tenant, :active?
    assert_nil @tenant.suspended_at
    assert_nil @tenant.suspended_by
  end

  test "停止中のテナントはもう一度止められず、有効なテナントは再開できない" do
    login_as_operator(@operator)
    @tenant.suspend!(by: @operator)

    get confirm_suspend_ops_tenant_path(@tenant)
    assert_response :not_found
    post suspend_ops_tenant_path(@tenant)
    assert_response :not_found

    @tenant.resume!
    post resume_ops_tenant_path(@tenant)
    assert_response :not_found
  end

  test "ログインしていなければ操作できない" do
    post suspend_ops_tenant_path(@tenant)
    assert_redirected_to ops_login_path
    assert_predicate @tenant.reload, :active?
  end
end
