require_relative "base"

class FilesUploadsTest < FilesIntegrationTest
  describe "アップロード" do
    setup do
      TenantContext.switch(tenant: @tenant) { grant(@sales, @member, :editor) }
      login(@member_user)
    end

    def prepare(name: "提案書.pdf", byte_size: 12, parent: @sales)
      post prepare_upload_files_api_nodes_path, params: {
        parent_id: parent.id, blob: { filename: name, byte_size:, checksum: "AAAAAAAAAAAAAAAAAAAAAA==", content_type: "application/pdf" },
      }, as: :json
    end

    test "1段目は確かめてから、中身を送る先を返す" do
      prepare

      assert_response :success
      assert json["signed_id"].present?
      assert_match %r{/rails/active_storage/disk/}, json.dig("direct_upload", "url")
    end

    test "1段目で、大きすぎる・同じ名前がある・容量が足りないを断る" do
      prepare(byte_size: Settings.files.max_upload_bytes + 1)
      assert_response :unprocessable_content
      assert_equal ["ファイルの大きさは 5 GB までです。"], json["errors"]

      prepare(name: "見積")
      assert_equal ["名前が同じフォルダの中のものと重複しています。"], json["errors"]

      TenantContext.switch(tenant: @tenant) { @tenant.files_setting.update!(storage_limit_bytes: 10) }
      prepare
      assert_equal ["ファイルを保存する容量の上限を超えるため、アップロードできません。"], json["errors"]
    end

    test "閲覧者は 403" do
      prepare(parent: @root)

      assert_response :forbidden
    end

    test "2段目で、中身の届いた blob をファイルとして登録する" do
      blob = uploaded_blob("提案の中身", "提案書.txt", by: @member)
      post upload_files_api_nodes_path, params: { parent_id: @sales.id, signed_blob_id: blob.signed_id }, as: :json

      assert_response :created
      get files_api_folder_path(@sales)
      assert_equal ["見積", "提案書.txt"], json["entries"].pluck("name")
      assert_equal blob.byte_size, json["entries"].last["byte_size"]
    end

    test "% や ? の入った名前もそのまま付け、同じ名前で上げると新しい版にする" do
      post upload_files_api_nodes_path, params: { parent_id: @sales.id, signed_blob_id: uploaded_blob("1", "100%_達成?.txt", by: @member).signed_id }, as: :json
      assert_equal ["100%_達成?.txt", nil], json.values_at("name", "version")

      post upload_files_api_nodes_path, params: { parent_id: @sales.id, signed_blob_id: uploaded_blob("2", "100%_達成?.txt", by: @member).signed_id }, as: :json
      assert_equal ["100%_達成?.txt", 2], json.values_at("name", "version")
    end

    test "2段目で、中身が届いていない blob や、使い回しの blob は 404" do
      waiting = ActiveStorage::Blob.create_before_direct_upload!(
        filename: "a.txt", byte_size: 1, checksum: "AAAAAAAAAAAAAAAAAAAAAA==", content_type: "text/plain",
        metadata: { uploaded_by: @member.id },
      )
      post upload_files_api_nodes_path, params: { parent_id: @sales.id, signed_blob_id: waiting.signed_id }, as: :json
      assert_response :not_found

      blob = uploaded_blob("x", "b.txt", by: @member)
      post upload_files_api_nodes_path, params: { parent_id: @sales.id, signed_blob_id: blob.signed_id }, as: :json
      assert_response :created
      post upload_files_api_nodes_path, params: { parent_id: @estimates.id, signed_blob_id: blob.signed_id }, as: :json
      assert_response :not_found
    end

    test "2段目で容量が埋まっていたら断り、届いた中身を消す" do
      blob = uploaded_blob("提案の中身", "提案書.txt", by: @member)
      TenantContext.switch(tenant: @tenant) { @tenant.files_setting.update!(storage_limit_bytes: 1) }

      assert_enqueued_with(job: ActiveStorage::PurgeJob) do
        post upload_files_api_nodes_path, params: { parent_id: @sales.id, signed_blob_id: blob.signed_id }, as: :json
      end
      assert_response :unprocessable_content
      assert_equal ["ファイルを保存する容量の上限を超えるため、アップロードできません。"], json["errors"]
    end

    test "2段目で、ほかの人が上げた blob は 404。signed_id が漏れても横取りできない" do
      blob = uploaded_blob("所有者の中身", "提案書.txt", by: @owner)
      post upload_files_api_nodes_path, params: { parent_id: @sales.id, signed_blob_id: blob.signed_id }, as: :json

      assert_response :not_found
    end

    test "上げた人の記録は、中身を調べて付帯情報を書き足しても残る" do
      blob = uploaded_blob("提案の中身", "提案書.txt", by: @member)
      blob.analyze

      assert_equal @member.id, blob.reload.metadata["uploaded_by"]
      assert blob.analyzed?
    end

    test "Active Storage 標準のダイレクトアップロードの受け口は塞いである" do
      post "/rails/active_storage/direct_uploads", params: { blob: { filename: "a.txt", byte_size: 1 } }, as: :json

      assert_response :not_found
    end
  end

  describe "ダウンロード" do
    setup do
      @file = TenantContext.switch(tenant: @tenant) do
        blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("評価の中身"), filename: "評価.txt")
        Files::Node.create_file!(parent: @sales, blob:, creator: @owner)
      end
    end

    test "閲覧できれば、期限付きの保存先の URL へ転送する" do
      login(@member_user)
      get download_files_api_node_path(@file)

      assert_response :redirect
      assert_match %r{/rails/active_storage/disk/.+/評価\.txt}, URI.decode_www_form_component(response.location)
      follow_redirect!
      assert_equal "評価の中身", response.body.force_encoding("UTF-8")
      assert_match(/attachment/, response.headers["Content-Disposition"])
    end

    test "閲覧できなければ 404" do
      TenantContext.switch(tenant: @tenant) { grant(@sales, @everyone, :none) }
      login(@member_user)
      get download_files_api_node_path(@file)

      assert_response :not_found
    end
  end

  describe "版" do
    setup do
      @file = TenantContext.switch(tenant: @tenant) do
        blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("版1"), filename: "仕様.txt")
        Files::Node.create_file!(parent: @sales, blob:, creator: @owner)
      end
    end

    def upload_new_blob(by:)
      uploaded_blob("版2の中身", "仕様.txt", by:)
    end

    test "同じ名前でアップロードすると、そのファイルの新しい版になる" do
      TenantContext.switch(tenant: @tenant) { grant(@sales, @member, :editor) }
      login(@member_user)

      post prepare_upload_files_api_nodes_path, params: {
        parent_id: @sales.id, blob: { filename: "仕様.txt", byte_size: 10, checksum: "AAAAAAAAAAAAAAAAAAAAAA==", content_type: "text/plain" },
      }, as: :json
      assert_response :success

      post upload_files_api_nodes_path, params: { parent_id: @sales.id, signed_blob_id: upload_new_blob(by: @member).signed_id }, as: :json
      assert_response :created
      assert_equal({ "id" => @file.id, "name" => "仕様.txt", "version" => 2 }, json)
      get files_api_folder_path(@sales)
      assert_equal 1, json["entries"].count { it["name"] == "仕様.txt" }
    end

    test "同じ名前のファイルを編集できなければ、新しい版にせず断る" do
      TenantContext.switch(tenant: @tenant) do
        grant(@sales, @member, :editor)
        grant(@file, @member, :viewer)
      end
      login(@member_user)

      post prepare_upload_files_api_nodes_path, params: {
        parent_id: @sales.id, blob: { filename: "仕様.txt", byte_size: 10, checksum: "AAAAAAAAAAAAAAAAAAAAAA==", content_type: "text/plain" },
      }, as: :json
      assert_equal ["同じ名前の「仕様.txt」がありますが、新しい版を足す権限がありません。"], json["errors"]

      post upload_files_api_nodes_path, params: { parent_id: @sales.id, signed_blob_id: upload_new_blob(by: @member).signed_id }, as: :json
      assert_response :forbidden
    end

    test "版の一覧を新しい順に返し、古い版も落とせ、ラベルを付け、最新に戻せる" do
      login(@owner_user)
      post files_api_node_versions_path(@file), params: { signed_blob_id: upload_new_blob(by: @owner).signed_id }, as: :json
      assert_equal 2, json["version"]

      get files_api_node_versions_path(@file)
      assert json["can_edit"]
      assert_equal [[2, true], [1, false]], json["versions"].map { [it["number"], it["current"]] }
      first = json["versions"].last["id"]

      get download_files_api_node_version_path(@file, first)
      follow_redirect!
      assert_equal "版1", response.body.force_encoding("UTF-8")

      patch files_api_node_version_path(@file, first), params: { label: "承認版" }, as: :json
      assert_response :no_content

      post restore_files_api_node_version_path(@file, first), as: :json
      assert_equal 3, json["version"]
      get files_api_node_versions_path(@file)
      assert_equal [[3, nil], [2, nil], [1, "承認版"]], json["versions"].map { [it["number"], it["label"]] }
    end

    test "閲覧者は一覧を見られるが、版を足す・ラベルを変える・最新に戻すはできない" do
      login(@member_user)
      get files_api_node_versions_path(@file)
      assert_not json["can_edit"]
      version = json["versions"].first["id"]

      post files_api_node_versions_path(@file), params: { signed_blob_id: upload_new_blob(by: @member).signed_id }, as: :json
      assert_response :forbidden
      patch files_api_node_version_path(@file, version), params: { label: "x" }, as: :json
      assert_response :forbidden
      post restore_files_api_node_version_path(@file, version), as: :json
      assert_response :forbidden
    end

    test "閲覧できないファイルの版は 404" do
      TenantContext.switch(tenant: @tenant) { grant(@sales, @everyone, :none) }
      login(@member_user)
      get files_api_node_versions_path(@file)

      assert_response :not_found
    end
  end
end
