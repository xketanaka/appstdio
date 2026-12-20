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

  def create_tenant(name: "テナントB", owner_email: "owner@example.com", owner_display_name: "Bさん")
    perform_enqueued_jobs do
      post ops_tenants_path, params: { tenant: { name:, owner_email:, owner_display_name: } }
    end
  end

  test "一覧から追加し、最初のオーナーを招待中として加えて、招待した人を書かない招待メールを送る" do
    ActionMailer::Base.deliveries.clear
    login_as_operator(@operator)
    get ops_tenants_path
    assert_select "a#new-tenant[href=?]", new_ops_tenant_path
    get new_ops_tenant_path
    assert_select "#tenant-form"

    create_tenant
    tenant = Tenant.find_by!(name: "テナントB")
    assert_redirected_to ops_tenant_path(tenant)

    owner = tenant.tenant_users.sole
    assert_predicate owner, :owner?
    assert_predicate owner, :invited?
    assert_equal "Bさん", owner.display_name
    assert_equal "owner@example.com", owner.user.email
    # 運営者画面は RLS を素通りするので、テナントで絞る
    assert_equal ["全員"], Group.everyone.where(tenant:).pluck(:name)

    mail = ActionMailer::Base.deliveries.last
    assert_equal ["owner@example.com"], mail.to
    body = mail.text_part.body.decoded
    assert_includes body, "AppStdio(テナントB) に招待されました。"
    assert_not_includes body, "さんから"
    assert_match %r{http://example\.com/invitations/\S+}, body
  end

  test "すでに別のテナントにいる人をオーナーにすると、ログインの URL を送る" do
    ActionMailer::Base.deliveries.clear
    login_as_operator(@operator)
    User.find_by!(email: "member@example.com").update!(last_signed_in_at: Time.current)

    create_tenant(owner_email: "member@example.com")

    body = ActionMailer::Base.deliveries.last.text_part.body.decoded
    assert_includes body, "http://example.com/login"
    assert_no_match %r{/invitations/}, body
  end

  test "オーナーを加えられなければ、テナントも作らない" do
    login_as_operator(@operator)

    assert_no_difference -> { Tenant.count } do
      create_tenant(owner_email: "not-an-email")
    end
    assert_response :unprocessable_entity
    assert_select "#tenant-form input[name=?][value=?]", "tenant[name]", "テナントB"

    assert_no_difference -> { Tenant.count } do
      create_tenant(owner_display_name: "")
    end
    assert_response :unprocessable_entity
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
