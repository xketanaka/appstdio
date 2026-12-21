require "test_helper"

class LoginFlowTest < ActionDispatch::IntegrationTest
  setup do
    @tenant = Tenant.setup!(name: "テナントA")
    @other_tenant = Tenant.setup!(name: "テナントB")
    @membership = create_member(@tenant, email: "a@example.com", display_name: "Aさん", role: :owner)
    @user = @membership.user
  end

  teardown do
    TenantContext.clear
  end

  test "所属が1件ならテナント選択を挟まずにホームへ入る" do
    get top_page_path
    assert_redirected_to login_path

    post login_path, params: { email: @user.email, password: PASSWORD }
    assert_redirected_to select_tenant_path

    follow_redirect!
    assert_redirected_to top_page_path

    follow_redirect!
    assert_response :success
    assert_select "dd", text: "Aさん"
  end

  test "所属が複数ならテナント選択画面が出る" do
    join(@other_tenant, display_name: "Bさん")

    post login_path, params: { email: @user.email, password: PASSWORD }
    follow_redirect!

    assert_response :success
    assert_select "#tenant-list li", 2

    post select_tenant_path, params: { tenant_id: @other_tenant.id }
    assert_redirected_to top_page_path

    follow_redirect!
    assert_select "dd", text: "Bさん"
  end

  test "選択済みなら所属が1件でも一覧を出す（切り替えの導線）" do
    login(@user)

    get select_tenant_path
    assert_response :success
    assert_select "#tenant-list li", 1
  end

  test "テナントを選ぶまでは業務画面に入れない" do
    join(@other_tenant, display_name: "Bさん")
    post login_path, params: { email: @user.email, password: PASSWORD }

    get top_page_path
    assert_redirected_to select_tenant_path
  end

  test "運営者画面は配信しない" do
    get "/ops"
    assert_response :not_found
  end

  test "パスワードが違うとログインできない" do
    post login_path, params: { email: @user.email, password: "wrong-password" }

    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /メールアドレスまたはパスワードが違います/
    assert_nil session[:user_token]
  end

  test "存在しないメールアドレスでもパスワード誤りと同じ応答になる" do
    post login_path, params: { email: "nobody@example.com", password: PASSWORD }

    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /メールアドレスまたはパスワードが違います/
  end

  test "同じ IP アドレスから同じアカウントへ3分に10回を超えて試すと、正しいパスワードでも受け付けない" do
    other = create_member(@tenant, email: "b@example.com", display_name: "Bさん", role: :member).user

    with_rate_limit_counting do
      # 大文字小文字を変えても同じアカウントとして数える
      5.times { post login_path, params: { email: @user.email, password: "wrong-password" } }
      5.times { post login_path, params: { email: @user.email.upcase, password: "wrong-password" } }
      assert_response :unprocessable_entity

      post login_path, params: { email: @user.email, password: PASSWORD }
      assert_response :too_many_requests
      assert_select "[role=alert]", text: /しばらく受け付けません/
      assert_nil session[:user_token]

      # 同じ IP アドレスでも、別のアカウントは巻き込まない
      post login_path, params: { email: other.email, password: PASSWORD }
      assert_redirected_to select_tenant_path
      delete logout_path

      travel 3.minutes + 1.second
      post login_path, params: { email: @user.email, password: PASSWORD }
      assert_redirected_to select_tenant_path
    end
  end

  test "同じ IP アドレスから、アカウントを替えながら3分に100回を超えて試すと受け付けない" do
    with_rate_limit_counting do
      100.times { post login_path, params: { email: "nobody#{it}@example.com", password: "wrong-password" } }
      assert_response :unprocessable_entity

      post login_path, params: { email: @user.email, password: PASSWORD }
      assert_response :too_many_requests
      assert_nil session[:user_token]
    end
  end

  test "メールアドレスの大文字小文字は区別されない" do
    post login_path, params: { email: "A@EXAMPLE.COM", password: PASSWORD }

    assert_redirected_to select_tenant_path
  end

  test "所属していないテナントには切り替えられない" do
    post login_path, params: { email: @user.email, password: PASSWORD }

    post select_tenant_path, params: { tenant_id: @other_tenant.id }
    assert_response :unprocessable_entity
    assert_nil session[:current_tenant_id]
  end

  test "所属が active でなければ選択肢に出ない" do
    TenantContext.switch(tenant: @tenant) { @membership.update!(status: :suspended) }

    post login_path, params: { email: @user.email, password: PASSWORD }
    follow_redirect!

    assert_response :success
    assert_select "#tenant-list li", 0
    assert_select "p", text: /所属しているテナントがありません/
  end

  test "停止中のテナントは選択肢に出ず、選べない" do
    join(@other_tenant, display_name: "Bさん")
    @other_tenant.update!(status: :suspended)

    post login_path, params: { email: @user.email, password: PASSWORD }
    follow_redirect!
    # 選べるのが1つだけになるので、選択を挟まずに入る
    assert_redirected_to top_page_path

    get select_tenant_path
    assert_select "#tenant-list li", 1
    assert_select "#tenant-list", text: /テナントB/, count: 0

    post select_tenant_path, params: { tenant_id: @other_tenant.id }
    assert_response :unprocessable_entity
  end

  test "入っているテナントが停止されると、次の操作から組織の選択に戻る" do
    login(@user)
    get top_page_path
    assert_response :success

    @tenant.update!(status: :suspended)
    get top_page_path
    assert_redirected_to select_tenant_path
    follow_redirect!
    assert_select "#tenant-list li", 0
  end

  test "ログイン前に見ようとしたページへ戻る" do
    join(@other_tenant, display_name: "Bさん")

    get top_page_path
    assert_redirected_to login_path

    post login_path, params: { email: @user.email, password: PASSWORD }
    post select_tenant_path, params: { tenant_id: @tenant.id }
    assert_redirected_to top_page_path
  end

  test "ログアウトするとセッションが破棄される" do
    login(@user)
    assert_equal @user, User.find_by_token_for(:session, session[:user_token])

    delete logout_path
    assert_redirected_to login_path
    assert_nil session[:user_token]
    assert_nil session[:current_tenant_id]

    get top_page_path
    assert_redirected_to login_path
  end

  test "ログイン時にセッションIDが再生成される" do
    get login_path
    session_before = session.id

    post login_path, params: { email: @user.email, password: PASSWORD }

    assert_not_equal session_before, session.id
  end

  test "last_signed_in_at が記録される" do
    assert_nil @user.last_signed_in_at

    post login_path, params: { email: @user.email, password: PASSWORD }

    assert_not_nil @user.reload.last_signed_in_at
  end

  private

  # 同じアカウントに、別のテナントの所属を足す
  def join(tenant, display_name:)
    TenantContext.switch(tenant: tenant) do
      TenantUser.create!(tenant: tenant, user: @user, display_name: display_name, role: :member, status: :active)
    end
  end
end
