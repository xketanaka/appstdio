require_relative "base"

class FilesAppTest < FilesIntegrationTest
  describe "入れ物のページ" do
    test "どの URL でも同じページを返し、Vue に設定を渡す" do
      login(@owner_user)

      [files_root_path, files_my_drive_path, files_folder_path(@sales), files_shared_items_path, files_trash_path].each do |path|
        get path
        assert_response :success
        assert_select "#files-app[data-config]", 1
      end

      config = JSON.parse(css_select("#files-app").first["data-config"])
      assert_equal "組織共有ドライブ", config.dig("messages", "sections", "shared_drive")
      assert config["admin_or_owner"]
      assert_not config["privileged"]
    end

    test "フォルダが無くても入れ物は返す。見つからない旨は API の応答を受けて Vue が出す" do
      login(@member_user)
      get files_folder_path(0)

      assert_response :success
    end

    test "メニューの「ファイル」から開ける" do
      login(@member_user)
      get top_page_path

      assert_select "dialog[data-drawer] a[href=?]", files_root_path
    end

    test "テナント未選択でアクセスすると、選択後に元のページへ戻る" do
      other = Tenant.setup!(name: "テナントB")
      TenantContext.switch(tenant: other) do
        TenantUser.create!(tenant: other, user: @member_user, display_name: "一般さん", status: :active)
      end
      post login_path, params: { email: @member_user.email, password: PASSWORD }

      get files_root_path
      assert_redirected_to select_tenant_path

      post select_tenant_path, params: { tenant_id: @tenant.id }
      assert_redirected_to files_root_path
    end

    test "未ログインではログイン画面へ転送する" do
      get files_root_path

      assert_redirected_to login_path
    end
  end

  describe "API の入口" do
    test "未ログインでは転送せず 401 を返す" do
      get files_api_tree_path

      assert_response :unauthorized
    end
  end

  describe "ファイル管理を利用しない" do
    setup do
      TenantContext.switch(tenant: @tenant) { @tenant.files_setting.update!(enabled: false) }
    end

    test "メニューに「ファイル」を出さず、画面も API も 404" do
      login(@owner_user)

      get top_page_path
      assert_select "dialog[data-drawer] a[href=?]", files_root_path, 0

      [files_root_path, files_folder_path(@sales), files_my_drive_path, files_trash_path, files_api_tree_path].each do |path|
        get path
        assert_response :not_found
      end
    end
  end
end
