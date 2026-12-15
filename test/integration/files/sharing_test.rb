require_relative "base"

class FilesSharingTest < FilesIntegrationTest
  describe "共有設定" do
    setup do
      TenantContext.switch(tenant: @tenant) do
        @sales_group = Group.create!(tenant: @tenant, name: "営業部")
        grant(@sales, @member, :manager)
        grant(@estimates, @sales_group, :editor)
        grant(@estimates, @everyone, :none)
      end
    end

    test "継承した設定を継承元と一緒に、このフォルダの設定と分けて返す" do
      login(@member_user)
      get files_api_node_permissions_path(@estimates)

      assert_response :success
      inherited = json["inherited"].to_h { [it.dig("subject", "name"), it.slice("role", "cancelled")] }
      assert_equal({ "全員" => { "role" => "viewer", "cancelled" => true },
                     "一般さん" => { "role" => "manager", "cancelled" => false } }, inherited)
      assert_equal "営業", json["inherited"].find { it.dig("subject", "name") == "一般さん" }.dig("from", "label")
      assert_equal [["営業部", "editor"]], json["own"].map { [it.dig("subject", "name"), it["role"]] }
      assert_equal ["営業部"], json["own"].first.dig("subject", "path")
    end

    test "見えない上位のフォルダは、継承元の名前を返さない" do
      folder = TenantContext.switch(tenant: @tenant) do
        grant(@hr, @owner, :editor)
        node(:folder, "面談", @hr).tap { grant(it, @member, :manager) }
      end
      login(@member_user)
      get files_api_node_permissions_path(folder)

      assert_nil json["inherited"].find { it.dig("subject", "name") == "管理者さん" }["from"]
    end

    test "差分をまとめて反映する" do
      login(@member_user)
      patch files_api_node_permissions_path(@estimates), params: { changes: [
        { subject_type: "group", subject_id: @sales_group.id, role: "viewer" },
        { subject_type: "group", subject_id: @everyone.id, role: "" },
        { subject_type: "tenant_user", subject_id: @owner.id, role: "editor" },
      ] }, as: :json

      assert_response :no_content
      roles = TenantContext.switch(tenant: @tenant) { @estimates.permissions.map { [it.subject.id, it.role] } }
      assert_equal [[@sales_group.id, "viewer"], [@owner.id, "editor"]].sort, roles.sort
    end

    test "管理者が1人もいなくなる変更は 422 で、何も変えない" do
      login(@member_user)
      patch files_api_node_permissions_path(@sales), params: { changes: [
        { subject_type: "tenant_user", subject_id: @member.id, role: "editor" },
      ] }, as: :json

      assert_response :unprocessable_content
      assert_match "管理者が1人もいなくなります", json["errors"].first
      assert TenantContext.switch(tenant: @tenant) { @sales.permissions.find_by(tenant_user: @member).role_manager? }
    end

    test "利用停止中の人・グループには、そのことを返す" do
      TenantContext.switch(tenant: @tenant) do
        @sales_group.suspend!(by: @owner)
        @owner.update!(status: :suspended)
        grant(@estimates, @owner, :viewer)
      end
      login(@member_user)
      get files_api_node_permissions_path(@estimates)

      assert_equal({ "営業部" => true, "管理者さん" => true }, json["own"].to_h { [it.dig("subject", "name"), it.dig("subject", "suspended")] })
      assert_not json["inherited"].first.dig("subject", "suspended")
    end

    test "利用者管理で削除された人には、そのことを返す" do
      TenantContext.switch(tenant: @tenant) do
        grant(@estimates, @owner, :viewer)
        @owner.mark_deleted!
      end
      login(@member_user)
      get files_api_node_permissions_path(@estimates)

      subject = json["own"].find { it.dig("subject", "name") == "管理者さん" }["subject"]
      assert_equal [false, true], subject.values_at("suspended", "deleted")
    end

    test "利用停止中のグループは新しく加えられない" do
      TenantContext.switch(tenant: @tenant) { @sales_group.suspend!(by: @owner) }
      login(@member_user)
      patch files_api_node_permissions_path(@sales), params: { changes: [
        { subject_type: "group", subject_id: @sales_group.id, role: "viewer" },
      ] }, as: :json

      assert_response :unprocessable_content
      assert_match "「営業部」", json["errors"].first
    end

    test "編集者には 403、見えない人には 404" do
      TenantContext.switch(tenant: @tenant) { grant(@sales, @owner, :editor) }
      login(@owner_user)
      get files_api_node_permissions_path(@sales)
      assert_response :forbidden
      patch files_api_node_permissions_path(@sales), params: { changes: [] }, as: :json
      assert_response :forbidden

      get files_api_node_permissions_path(@hr)
      assert_response :not_found
    end

    test "項目とフォルダに、共有設定を変えられるかを返す" do
      login(@member_user)
      get files_api_folder_path(@root)
      assert_equal [true, false], json["entries"].select { it["name"].in?(%w[営業 議事録.docx]) }.sort_by { it["kind"] }
        .reverse.map { it["manageable"] }

      get files_api_folder_path(@sales)
      assert json["can_share"]
    end

    test "マイドライブのルートは、本人でも共有設定できない" do
      root = TenantContext.switch(tenant: @tenant) { Files::Drive.personal_root(@member) }
      login(@member_user)
      get files_api_folder_path(root)
      assert_not json["can_share"]

      get files_api_node_permissions_path(root)
      assert_response :not_found
      patch files_api_node_permissions_path(root), params: { changes: [
        { subject_type: "group", subject_id: @everyone.id, role: "viewer" },
      ] }, as: :json
      assert_response :not_found
    end

    test "加える相手の候補は、有効なグループと有効・招待中の人" do
      TenantContext.switch(tenant: @tenant) do
        Group.create!(tenant: @tenant, name: "営業2部").suspend!(by: @owner)
        @owner.update!(status: :suspended)
      end
      login(@member_user)
      get files_api_share_candidates_path, params: { q: "営業" }

      assert_equal ["営業部"], json["candidates"].pluck("name")
      assert_equal [["営業部"]], json["candidates"].pluck("path")

      get files_api_share_candidates_path, params: { q: "" }
      names = json["candidates"].pluck("name")
      assert_includes names, "全員"
      assert_includes names, "一般さん"
      assert_not_includes names, "管理者さん"
    end
  end

  describe "特権モード" do
    test "管理者は特権モードにすると権限の無いフォルダも開ける" do
      login(@owner_user)
      get files_api_folder_path(@hr)
      assert_response :not_found

      post files_api_privileged_mode_path
      assert_response :no_content

      get files_api_folder_path(@hr)
      assert_response :success
      get files_root_path
      assert JSON.parse(css_select("#files-app").first["data-config"])["privileged"]
    end

    test "特権モードでは、所属していないグループのグループドライブも左ペインに並ぶ" do
      TenantContext.switch(tenant: @tenant) { Files::Drive.group_root(Group.create!(tenant: @tenant, name: "営業部")) }
      login(@owner_user)

      get files_api_tree_path
      assert_empty json["group_drives"]

      post files_api_privileged_mode_path
      get files_api_tree_path
      assert_equal %w[営業部], json["group_drives"].pluck("name")
    end

    test "終えると付与された権限での表示に戻る" do
      login(@owner_user)
      post files_api_privileged_mode_path

      delete files_api_privileged_mode_path
      assert_response :no_content

      get files_api_folder_path(@hr)
      assert_response :not_found
    end

    test "一般の利用者は切り替えられない" do
      login(@member_user)
      post files_api_privileged_mode_path

      assert_response :not_found
      get files_root_path
      assert_not JSON.parse(css_select("#files-app").first["data-config"])["admin_or_owner"]
    end

    test "テナントを切り替えると解除される" do
      other = Tenant.setup!(name: "テナントB")
      TenantContext.switch(tenant: other) do
        TenantUser.create!(tenant: other, user: @owner_user, display_name: "管理者さん", role: :owner, status: :active)
      end
      post login_path, params: { email: @owner_user.email, password: PASSWORD }
      post select_tenant_path, params: { tenant_id: @tenant.id }
      post files_api_privileged_mode_path

      post select_tenant_path, params: { tenant_id: other.id }
      post select_tenant_path, params: { tenant_id: @tenant.id }

      get files_api_folder_path(@hr)
      assert_response :not_found
    end
  end

  describe "グループドライブの設定" do
    setup do
      TenantContext.switch(tenant: @tenant) do
        @company = Group.create!(tenant: @tenant, name: "全社")
        @sales_group = Group.create!(tenant: @tenant, parent: @company, name: "営業部")
        @sales1_group = Group.create!(tenant: @tenant, parent: @sales_group, name: "営業1課")
        @general_group = Group.create!(tenant: @tenant, parent: @company, name: "総務部")
        GroupMember.create!(tenant: @tenant, group: @sales_group, tenant_user: @member, role: :leader)
        Files::Drive.group_root(@sales1_group)
      end
    end

    test "グループ管理者には、管理する部署（下位を含む）を、使っているかと一緒に返す" do
      login(@member_user)

      get files_api_group_drives_path

      assert_equal [
        { "id" => @sales_group.id, "name" => "営業部", "path" => %w[全社 営業部], "enabled" => false },
        { "id" => @sales1_group.id, "name" => "営業1課", "path" => %w[全社 営業部 営業1課], "enabled" => true },
      ], json["groups"]
      get files_api_tree_path
      assert json["can_manage_group_drives"]
    end

    test "使うようにすると左ペインに出て、使わないにするときは中身をゴミ箱へ移すかを選べる" do
      login(@member_user)

      post enable_files_api_group_drive_path(@sales_group)
      assert_response :no_content
      # 営業1課のドライブは使っているが、営業部の人は下位の営業1課には属さないので並ばない
      get files_api_tree_path
      assert_equal %w[営業部], json["group_drives"].pluck("name")

      root = TenantContext.switch(tenant: @tenant) do
        Files::Drive.find_by!(group: @sales_group).root.tap { node(:folder, "見積", it) }
      end
      post disable_files_api_group_drive_path(@sales_group), params: { trash: true }, as: :json
      assert_response :no_content

      get files_api_tree_path
      assert_empty json["group_drives"]
      TenantContext.switch(tenant: @tenant) { assert root.children.first.deleted_at }
    end

    test "管理していない部署は設定できず、設定できるものが無ければ「⋮」も出さない" do
      login(@member_user)

      post enable_files_api_group_drive_path(@general_group)
      assert_response :not_found

      TenantContext.switch(tenant: @tenant) { GroupMember.where(tenant_user: @member).update_all(role: "member") }
      get files_api_tree_path
      assert_not json["can_manage_group_drives"]
      get files_api_group_drives_path
      assert_equal [], json["groups"]
    end
  end
end
