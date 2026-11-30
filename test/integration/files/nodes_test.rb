require_relative "base"

class FilesNodesTest < FilesIntegrationTest
  describe "移動" do
    test "移動元の親と移動先の両方を編集できれば移せ、移動先の一覧に出る" do
      TenantContext.switch(tenant: @tenant) { grant(@root, @member, :editor) }
      login(@member_user)
      post move_files_api_nodes_path, params: { node_ids: [@minutes.id, @estimates.id], destination_id: @sales.id }, as: :json

      assert_response :no_content
      get files_api_folder_path(@sales)
      assert_equal ["見積", "議事録.docx"], json["entries"].pluck("name")
    end

    test "移動元か移動先のどちらかを編集できなければ 403" do
      TenantContext.switch(tenant: @tenant) { grant(@sales, @member, :editor) }
      login(@member_user)

      post move_files_api_nodes_path, params: { node_ids: [@estimates.id], destination_id: @root.id }, as: :json
      assert_response :forbidden, "移動先のルートは閲覧のみ"

      post move_files_api_nodes_path, params: { node_ids: [@minutes.id], destination_id: @sales.id }, as: :json
      assert_response :forbidden, "移動元のルートは閲覧のみ"
    end

    test "移せない理由は 422 で返す" do
      TenantContext.switch(tenant: @tenant) { grant(@root, @member, :editor) }
      login(@member_user)

      post move_files_api_nodes_path, params: { node_ids: [@sales.id], destination_id: @estimates.id }, as: :json

      assert_response :unprocessable_content
      assert_equal ["「営業」は、それ自身やその中のフォルダへは移動できません。"], json["errors"]
    end

    test "ドライブのルートや存在しないものは 404" do
      TenantContext.switch(tenant: @tenant) { grant(@root, @member, :editor) }
      login(@member_user)

      post move_files_api_nodes_path, params: { node_ids: [@root.id], destination_id: @sales.id }, as: :json
      assert_response :not_found

      post move_files_api_nodes_path, params: { node_ids: [0], destination_id: @sales.id }, as: :json
      assert_response :not_found
    end
  end

  describe "名前の変更・ゴミ箱・復元" do
    setup do
      TenantContext.switch(tenant: @tenant) { grant(@root, @member, :editor) }
      login(@member_user)
    end

    test "名前を変える。同じ名前があれば 422" do
      patch rename_files_api_node_path(@minutes), params: { name: "議事録.md" }, as: :json
      assert_response :no_content

      patch rename_files_api_node_path(@minutes), params: { name: "営業" }, as: :json
      assert_response :unprocessable_content
      assert_equal ["名前が同じフォルダの中のものと重複しています。"], json["errors"]
    end

    test "ゴミ箱へ入れると一覧から消えてゴミ箱に出て、復元で戻る" do
      post trash_files_api_nodes_path, params: { node_ids: [@sales.id, @minutes.id] }, as: :json
      assert_response :no_content
      get files_api_drives_shared_path
      assert_equal ["人事"], json["entries"].pluck("name")
      get files_api_folder_path(@estimates)
      assert_response :not_found, "配下も一緒にゴミ箱に入る"
      get files_api_trash_path
      assert_equal ["営業", "議事録.docx"], json["entries"].pluck("name").sort

      post restore_files_api_nodes_path, params: { node_ids: [@sales.id] }, as: :json
      assert_response :no_content
      get files_api_folder_path(@estimates)
      assert_response :success
    end

    test "ゴミ箱に出ていない配下は、それだけを復元できない" do
      post trash_files_api_nodes_path, params: { node_ids: [@sales.id] }, as: :json
      post restore_files_api_nodes_path, params: { node_ids: [@estimates.id] }, as: :json

      assert_response :not_found
    end

    test "完全に削除するとゴミ箱から消え、復元できない。ゴミ箱に無いものは消せない" do
      post purge_files_api_nodes_path, params: { node_ids: [@sales.id] }, as: :json
      assert_response :not_found

      post trash_files_api_nodes_path, params: { node_ids: [@sales.id] }, as: :json
      post purge_files_api_nodes_path, params: { node_ids: [@sales.id] }, as: :json
      assert_response :no_content
      get files_api_trash_path
      assert_empty json["entries"]
      post restore_files_api_nodes_path, params: { node_ids: [@sales.id] }, as: :json
      assert_response :not_found
    end

    test "完全削除も、親フォルダを編集できなければ 403" do
      TenantContext.switch(tenant: @tenant) do
        grant(@sales, @member, :viewer)
        Files::Node.trash!([@estimates], actor: @owner)
      end

      post purge_files_api_nodes_path, params: { node_ids: [@estimates.id] }, as: :json
      assert_response :forbidden
    end

    test "親フォルダを編集できなければ 403" do
      TenantContext.switch(tenant: @tenant) { grant(@sales, @member, :viewer) }

      post trash_files_api_nodes_path, params: { node_ids: [@estimates.id] }, as: :json
      assert_response :forbidden
      patch rename_files_api_node_path(@estimates), params: { name: "見積書" }, as: :json
      assert_response :forbidden
    end
  end

  describe "ゴミ箱" do
    test "親フォルダの編集者には削除したものが、削除した人と一緒に出る" do
      TenantContext.switch(tenant: @tenant) do
        grant(@sales, @member, :editor)
        trashed = file("古い見積.pdf", @sales, byte_size: 2048)
        trashed.update!(deleted_at: Time.current, deleted_root_id: trashed.id, deleted_by: @owner)
      end
      login(@member_user)
      get files_api_trash_path

      assert_equal 1, json["entries"].size
      assert_equal(
        { "name" => "古い見積.pdf", "deleted_by" => "管理者さん", "byte_size" => 2048 },
        json["entries"].first.slice("name", "deleted_by", "byte_size"),
      )
    end

    test "閲覧者には出ない" do
      TenantContext.switch(tenant: @tenant) do
        trashed = file("古い見積.pdf", @sales)
        trashed.update!(deleted_at: Time.current, deleted_root_id: trashed.id)
      end
      login(@member_user)
      get files_api_trash_path

      assert_empty json["entries"]
    end
  end
end
