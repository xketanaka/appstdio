require_relative "base"

class FilesFoldersTest < FilesIntegrationTest
  describe "フォルダ" do
    test "組織共有ドライブのルートを一覧する" do
      login(@member_user)
      get files_api_drives_shared_path

      assert_response :success
      assert_equal({ "id" => @root.id, "label" => "組織共有ドライブ" }, json["folder"])
      assert_equal "shared_drive", json["section"]
      assert_equal ["営業", "人事", "議事録.docx"], json["entries"].pluck("name")
      assert_equal(
        { "kind" => "file", "readable" => true, "owner" => "管理者さん", "byte_size" => 25_088 },
        json["entries"].last.slice("kind", "readable", "owner", "byte_size"),
      )
      assert_nil json["entries"].first["byte_size"], "フォルダにサイズは無い"
    end

    test "権限の無い項目は名前だけを返し、付帯情報は返さない" do
      TenantContext.switch(tenant: @tenant) { grant(@minutes, @everyone, :none) }
      login(@member_user)
      get files_api_drives_shared_path

      hr, minutes = json["entries"].values_at(1, 2)
      [hr, minutes].each do |entry|
        assert_not entry["readable"]
        assert_nil entry["owner"]
        assert_nil entry["updated_at"]
        assert_nil entry["byte_size"]
      end
      assert_equal "議事録.docx", minutes["name"]
    end

    test "サブフォルダではパンくずに上位のフォルダが出る" do
      login(@member_user)
      get files_api_folder_path(@estimates)

      assert_equal "見積", json.dig("folder", "label")
      assert_equal ["組織共有ドライブ", "営業"], json["breadcrumbs"].pluck("label")
      assert_not json["via_shared"]
      assert_empty json["entries"]
    end

    test "権限の無いフォルダは 404" do
      login(@member_user)
      get files_api_folder_path(@hr)

      assert_response :not_found
    end

    test "存在しないフォルダやファイルは 404" do
      login(@member_user)

      get files_api_folder_path(0)
      assert_response :not_found

      get files_api_folder_path(@minutes)
      assert_response :not_found
    end

    test "編集できるかを返す" do
      login(@member_user)
      get files_api_folder_path(@sales)
      assert_not json["can_edit"]

      TenantContext.switch(tenant: @tenant) { grant(@sales, @member, :editor) }
      get files_api_folder_path(@sales)
      assert json["can_edit"]
    end
  end

  describe "フォルダの作成" do
    test "編集者はフォルダを作れ、作った人が管理者になる" do
      TenantContext.switch(tenant: @tenant) { grant(@sales, @member, :editor) }
      login(@member_user)
      post files_api_folders_path, params: { parent_id: @sales.id, name: "提案書" }, as: :json

      assert_response :created
      assert_equal "提案書", json["name"]
      get files_api_folder_path(json["id"])
      assert_response :success
      assert_equal "提案書", json.dig("folder", "label")
      assert json["can_edit"]
    end

    test "同じ名前や空の名前は 422 で理由を返す" do
      TenantContext.switch(tenant: @tenant) { grant(@sales, @member, :editor) }
      login(@member_user)

      post files_api_folders_path, params: { parent_id: @sales.id, name: "見積" }, as: :json
      assert_response :unprocessable_content
      assert_equal ["名前が同じフォルダの中のものと重複しています。"], json["errors"]

      post files_api_folders_path, params: { parent_id: @sales.id, name: "  " }, as: :json
      assert_response :unprocessable_content
      assert_equal ["名前が入力されていません。"], json["errors"]
    end

    test "閲覧者は 403、閲覧できないフォルダは 404" do
      login(@member_user)

      post files_api_folders_path, params: { parent_id: @sales.id, name: "提案書" }, as: :json
      assert_response :forbidden

      post files_api_folders_path, params: { parent_id: @hr.id, name: "提案書" }, as: :json
      assert_response :not_found
      assert_equal 0, TenantContext.switch(tenant: @tenant) { Files::Node.where(name: "提案書").count }
    end
  end

  describe "マイドライブ" do
    test "初めて開いたときに作られ、他の利用者は開けない" do
      login(@member_user)
      get files_api_drives_mine_path

      assert_response :success
      assert_equal "マイドライブ", json.dig("folder", "label")
      assert_equal "my_drive", json["section"]
      assert json["can_edit"]

      root_id = json.dig("folder", "id")
      delete logout_path
      login(@owner_user)
      get files_api_folder_path(root_id)
      assert_response :not_found
    end
  end

  describe "左ペインのツリー" do
    test "ドライブのルートと直下のフォルダを、開けるか・子のフォルダがあるかと一緒に返す" do
      login(@member_user)
      get files_api_tree_path

      assert_equal @root.id, json.dig("shared_drive", "id")
      assert_equal(
        [
          { "id" => @sales.id, "name" => "営業", "readable" => true, "has_children" => true },
          { "id" => @hr.id, "name" => "人事", "readable" => false, "has_children" => false },
        ],
        json.dig("shared_drive", "folders"),
      )
      assert_nil json["my_drive"], "マイドライブはまだ作られていない"
    end

    test "テナント全体の使用量と上限を返す" do
      TenantContext.switch(tenant: @tenant) { @tenant.files_setting.update!(storage_used_bytes: 1024) }
      login(@member_user)

      get files_api_tree_path

      assert_equal({ "used_bytes" => 1024, "limit_bytes" => 10.gigabytes }, json["storage"])
    end

    test "所属するグループ（上位を含む）の、使っているグループドライブを返す" do
      TenantContext.switch(tenant: @tenant) do
        sales = Group.create!(tenant: @tenant, name: "営業部")
        sales1 = Group.create!(tenant: @tenant, parent: sales, name: "営業1課")
        general = Group.create!(tenant: @tenant, name: "総務部")
        GroupMember.create!(tenant: @tenant, group: sales1, tenant_user: @member)
        @sales_drive = Files::Drive.group_root(sales)
        node(:folder, "見積", @sales_drive)
        Files::Drive.group_root(general)
        Files::Drive.group_root(sales1).drive.disable!(actor: @owner, trash: false)
      end
      login(@member_user)

      get files_api_tree_path

      assert_equal [{ "id" => @sales_drive.id, "name" => "営業部", "readable" => true, "has_children" => true }],
        json["group_drives"]
      assert_equal [], json["project_drives"]
    end

    test "プロジェクト機能を利用していれば、参加しているプロジェクトのドライブを作って返す" do
      TenantContext.switch(tenant: @tenant) do
        @project = Group.create!(tenant: @tenant, kind: :project, parent: Group.project_root_of!(@tenant), name: "基幹システム更改")
        GroupMember.create!(tenant: @tenant, group: @project, tenant_user: @member)
      end
      login(@member_user)

      get files_api_tree_path
      assert_equal [], json["project_drives"], "利用しないあいだは出さない"

      TenantContext.switch(tenant: @tenant) { @tenant.setting.update!(projects_enabled: true) }
      get files_api_tree_path

      root = TenantContext.switch(tenant: @tenant) { Files::Drive.find_by!(group: @project).root }
      assert_equal [{ "id" => root.id, "name" => "基幹システム更改", "readable" => true, "has_children" => false }],
        json["project_drives"]

      get files_api_folder_path(root)
      assert_equal "project_drives", json["section"]
      assert_equal({ "id" => root.id, "label" => "基幹システム更改" }, json["folder"])
      assert json["can_edit"]
    end

    test "指定した親の直下のフォルダを返す。開けないフォルダの中は返さない" do
      TenantContext.switch(tenant: @tenant) { node(:folder, "面談", @hr) }
      login(@member_user)
      get files_api_tree_children_path, params: { parent_ids: [@sales.id, @hr.id] }

      assert_equal [@sales.id.to_s], json.keys
      assert_equal ["見積"], json[@sales.id.to_s].pluck("name")
      assert_not json[@sales.id.to_s].first["has_children"]
    end
  end

  describe "グループドライブ・プロジェクトドライブの区分" do
    setup do
      TenantContext.switch(tenant: @tenant) do
        sales = Group.create!(tenant: @tenant, name: "営業部")
        sales1 = Group.create!(tenant: @tenant, parent: sales, name: "営業1課")
        GroupMember.create!(tenant: @tenant, group: sales1, tenant_user: @member)
        @sales_root = Files::Drive.group_root(sales)
        @sales1_root = Files::Drive.group_root(sales1)
        @general_root = Files::Drive.group_root(Group.create!(tenant: @tenant, name: "総務部"))
        @estimate = node(:folder, "見積", @sales_root)
      end
    end

    test "左ペインと同じドライブを、グループの名前のフォルダとして並べる" do
      login(@member_user)
      get files_api_drive_section_path("group_drives")

      assert_response :success
      assert_equal [[@sales_root.id, "営業部"], [@sales1_root.id, "営業1課"]], json["entries"].map { it.values_at("id", "name") }
      assert json["entries"].all? { it["kind"] == "folder" && it["readable"] }

      get files_api_drive_section_path("project_drives")
      assert_equal [], json["entries"]
    end

    test "特権モードでは、所属していないグループのドライブも並べる" do
      login(@owner_user)
      get files_api_drive_section_path("group_drives")
      assert_equal [], json["entries"]

      post files_api_privileged_mode_path
      get files_api_drive_section_path("group_drives")
      assert_equal %w[営業部 営業1課 総務部], json["entries"].pluck("name")
    end

    test "ドライブの中を開くと、区分がグループドライブになる" do
      login(@member_user)
      get files_api_folder_path(@estimate)

      assert_equal "group_drives", json["section"]
      assert_not json["via_shared"]
      assert_equal [{ "id" => @sales_root.id, "label" => "営業部" }], json["breadcrumbs"]
    end

    test "区分から検索すると、並べたドライブの中だけを探す" do
      TenantContext.switch(tenant: @tenant) { node(:folder, "見積の控え", @general_root) }
      login(@member_user)
      get files_api_search_path, params: { q: "見積", in: "group_drives" }

      assert_equal({ "in" => "group_drives", "label" => "グループドライブ" }, json["origin"])
      assert_equal ["見積"], json["entries"].pluck("name")
    end
  end

  describe "共有されたアイテム" do
    test "親が見えず自分に共有されたものを並べる" do
      TenantContext.switch(tenant: @tenant) { grant(@review, @member, :viewer) }
      login(@member_user)
      get files_api_shared_path

      assert_equal ["評価.xlsx"], json["entries"].pluck("name")
    end

    test "共有されたフォルダを開くと、パンくずは共有されたアイテムから始まる" do
      shared = TenantContext.switch(tenant: @tenant) do
        node(:folder, "面談", @hr).tap { |folder| grant(folder, @member, :viewer) }
      end
      login(@member_user)
      get files_api_folder_path(shared)

      assert_response :success
      assert json["via_shared"]
      assert_empty json["breadcrumbs"], "閲覧できない人事・ルートは出さない"
      assert_equal "shared_drive", json["section"]
    end

    test "internal のプロジェクトのドライブは、参加していない人にはプロジェクト名のフォルダとして並べる" do
      root = TenantContext.switch(tenant: @tenant) do
        @tenant.setting.update!(projects_enabled: true)
        project = Project.build(tenant: @tenant).tap { it.save_with(name: "社内改善", label_names: []) }
        project.update_settings(visibility: "internal", drive_enabled: true)
        Files::Drive.find_by!(group: project.group).root
      end
      login(@member_user)

      get files_api_shared_path
      assert_equal [{ "id" => root.id, "name" => "社内改善", "editable" => true }],
        json["entries"].map { it.slice("id", "name", "editable") }

      get files_api_tree_path
      assert_equal [], json["project_drives"], "参加していないので左ペインには出さない"

      get files_api_folder_path(root)
      assert json["via_shared"], "左ペインに無いので、共有されたアイテムから来たものとして示す"
      assert json["can_edit"]
    end
  end
end
