require "test_helper"

class MainMenuTest < ActionDispatch::IntegrationTest
  setup do
    @tenant = Tenant.setup!(name: "テナントA")
    @member = create_member(@tenant, email: "a@example.com", display_name: "Aさん", role: :owner)
  end

  teardown do
    TenantContext.clear
  end

  test "ログイン後はメニューを開くボタンとスライドメニューが出る" do
    login(@member)
    get top_page_path

    assert_select "button[data-drawer-open]"
    assert_select "dialog[data-drawer]" do
      assert_select "nav a[href=?]", files_root_path
      assert_select "nav span[aria-disabled=true]", 2
      assert_select "nav", text: /ページ/
      assert_select "nav", text: /チャット/
    end
  end

  test "未ログインの画面にはメニューを出さない" do
    get login_path

    assert_response :success
    assert_select "button[data-drawer-open]", 0
    assert_select "dialog[data-drawer]", 0
  end
end
