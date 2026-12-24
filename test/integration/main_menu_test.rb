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
      assert_select "nav span[aria-disabled=true]", 4
      %w[課題 ワークフロー ページ チャット].each { assert_select "nav span[aria-disabled=true]", text: /#{it}/ }
      # どの項目にもアイコンを添える（使える項目はファイルと管理）
      assert_select "nav > a svg[aria-hidden=true]", 2
      assert_select "nav span[aria-disabled=true] svg[aria-hidden=true]", 4
    end
  end

  test "管理の画面の左ペインの機能名にも、メニューと同じアイコンを添える" do
    login(@member)
    get management_users_path

    assert_select "#side-pane > div:first-child", text: /管理/ do
      assert_select "svg[aria-hidden=true]", 1
    end
  end

  test "未ログインの画面にはメニューを出さない" do
    get login_path

    assert_response :success
    assert_select "button[data-drawer-open]", 0
    assert_select "dialog[data-drawer]", 0
  end
end
