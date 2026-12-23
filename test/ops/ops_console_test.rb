require "test_helper"

# 通常の bin/rails test では動かない。bin/rails test:ops で実行する
class OpsConsoleTest < ActionDispatch::IntegrationTest
  setup do
    unless Rails.configuration.x.ops_console
      skip("運営者画面のテストは bin/rails test:ops で実行する")
    end

    @tenant_a = Tenant.setup!(name: "テナントA")
    @tenant_b = Tenant.setup!(name: "テナントB")
    @operator = create_operator(email: "operator@example.com", display_name: "運用担当")
    @tenant_member = create_member(@tenant_a, email: "member@example.com", display_name: "Aさん", role: :member).user
  end

  test "運営者としてログインしテナント一覧を見る" do
    get ops_root_path
    assert_redirected_to ops_login_path

    post ops_login_path, params: { email: @operator.email, password: PASSWORD }
    assert_redirected_to ops_root_path

    follow_redirect!
    assert_response :success
    assert_select "#tenant-table tbody tr", 2
    assert_select "td", text: "テナントA"
    assert_select "td", text: "テナントB"
  end

  test "所属ユーザ数はテナントを跨いで数えられる" do
    login_as_operator(@operator)
    get ops_root_path

    assert_select "#tenant-table tbody tr:first-child td:nth-child(3)", text: "1"
    assert_select "#tenant-table tbody tr:last-child td:nth-child(3)", text: "0"
  end

  test "所属ユーザ数に、利用者管理で削除した人は数えない" do
    deleted = User.create!(email: "deleted@example.com", password: PASSWORD)
    TenantUser.create!(tenant: @tenant_a, user: deleted, display_name: "削除さん", status: :deleted)
    login_as_operator(@operator)
    get ops_root_path

    assert_select "#tenant-table tbody tr:first-child td:nth-child(3)", text: "1"
  end

  test "テナントコンテキストを設定しなくても所属情報が見える" do
    assert_nil TenantContext.tenant_id
    assert_equal 1, TenantUser.count
  end

  test "利用者のアカウントでは正しいパスワードでも入れない" do
    post ops_login_path, params: { email: @tenant_member.email, password: PASSWORD }

    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /メールアドレスまたはパスワードが違います/
    assert_nil session[:operator_token]
  end

  test "同じメールアドレスの利用者がいても、運営者のパスワードでしか入れない" do
    User.create!(email: @operator.email, password: "user-password")

    post ops_login_path, params: { email: @operator.email, password: "user-password" }
    assert_response :unprocessable_entity

    post ops_login_path, params: { email: @operator.email, password: PASSWORD }
    assert_redirected_to ops_root_path
  end

  test "停止中の運営者はログインできない" do
    @operator.update!(status: :suspended)

    post ops_login_path, params: { email: @operator.email, password: PASSWORD }
    assert_response :unprocessable_entity
    assert_nil session[:operator_token]
  end

  test "招待中の運営者は、パスワードが合ってもログインできない" do
    @operator.update!(status: :invited)

    post ops_login_path, params: { email: @operator.email, password: PASSWORD }
    assert_response :unprocessable_entity
    assert_nil session[:operator_token]
  end

  # 数え方の細かい決まりは利用者側（test/integration/login_flow_test.rb）で確かめる。同じ仕組みを入れていること
  test "同じ IP アドレスから同じアカウントへ3分に10回を超えて試すと、正しいパスワードでも受け付けない" do
    with_rate_limit_counting do
      10.times { post ops_login_path, params: { email: @operator.email, password: "wrong-password" } }
      assert_response :unprocessable_entity

      post ops_login_path, params: { email: @operator.email, password: PASSWORD }
      assert_response :too_many_requests
      assert_select "[role=alert]", text: /しばらく受け付けません/
      assert_nil session[:operator_token]

      travel 3.minutes + 1.second
      post ops_login_path, params: { email: @operator.email, password: PASSWORD }
      assert_redirected_to ops_root_path
    end
  end

  test "パスワードを変えると、他の端末のログインは切れる" do
    login_as_operator(@operator)
    get ops_root_path
    assert_response :success

    @operator.update!(password: "newpassword1")
    get ops_root_path
    assert_redirected_to ops_login_path
  end

  test "ログイン中に停止すると入れなくなる" do
    login_as_operator(@operator)
    @operator.update!(status: :suspended)

    get ops_root_path
    assert_redirected_to ops_login_path
  end

  test "ログイン前に見ようとしたページへ戻る" do
    get ops_tenants_path
    assert_redirected_to ops_login_path

    post ops_login_path, params: { email: @operator.email, password: PASSWORD }
    assert_redirected_to ops_tenants_path
  end

  test "ログアウトすると運営者画面に入れなくなる" do
    login_as_operator(@operator)

    delete ops_logout_path
    assert_redirected_to ops_login_path
    assert_nil session[:operator_token]

    get ops_root_path
    assert_redirected_to ops_login_path
  end

  test "メニューからテナント一覧と運営者へ行ける" do
    login_as_operator(@operator)
    get ops_root_path

    assert_select "button[data-drawer-open]"
    assert_select "dialog[data-drawer]" do
      assert_select "a[href=?]", ops_tenants_path
      assert_select "a[href=?]", ops_operators_path
      assert_select "span[aria-disabled=true]", 0
    end
  end

  test "ログイン前の画面にはメニューを出さない" do
    get ops_login_path

    assert_response :success
    assert_select "button[data-drawer-open]", 0
    assert_select "dialog[data-drawer]", 0
  end

  test "利用テナント側の画面は配信しない" do
    get "/login"
    assert_response :not_found

    get "/select_tenant"
    assert_response :not_found
  end
end
