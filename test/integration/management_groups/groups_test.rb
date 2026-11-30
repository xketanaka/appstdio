require_relative "base"

class ManagementGroupsTest < ManagementGroupsIntegrationTest
  test "グループの階層をツリーで出し、利用停止中のグループは出さない" do
    login(@admin)
    get management_groups_path
    assert_response :success

    assert_select "#group-tree #everyone-group a[href=?]", management_group_path(@everyone), text: "全員"
    assert_select "#group-tree a[href=?]", management_group_path(@sales), text: "営業本部"
    assert_select "#group-tree details > summary a", text: "全社"
    assert_select "#group-tree details details > summary a", text: "営業本部"
    assert_select "#group-tree details details > div a", text: "第一営業部"
    assert_select "#group-tree", text: /旧企画部/, count: 0
    assert_select "#group-detail", 0
  end

  test "グループを選ぶと詳細を参照だけで出し、「⋮」に編集・メンバーの編集・下位グループの追加を並べる" do
    login(@admin)
    get management_group_path(@sales)
    assert_response :success

    assert_select "#group-tree a[aria-current=page]", text: "営業本部"
    assert_select "details#group-actions summary[aria-label=?]", "グループの操作"
    assert_equal [["グループを編集", edit_management_group_path(@sales)],
                  ["メンバーを編集", edit_members_management_group_path(@sales)],
                  ["下位グループを追加", new_management_group_path(parent_id: @sales)]],
      css_select("#group-actions a").map { [it.text.strip, it["href"]] }
    assert_select "#group-header h2", text: "営業本部"
    assert_select "#group-detail" do
      assert_select "input, select, button", 0
      assert_select "#direct-members h3", text: "所属メンバー（2人）"
      assert_select "#direct-members tr", 2

      # 下位グループのメンバーは人数だけ出して閉じておき、一覧は開いたときに読み込む。
      # 田中さんは2つの部にいるが1人と数える
      assert_select "details#sub-members:not([open])" do
        assert_select "summary h3", text: "下位グループに所属するメンバー（3人）"
        assert_select "summary", text: /表示する/
        assert_select "li[data-load-more=?]", sub_members_management_group_path(@sales, page: 1)
      end
    end

    get management_group_path(@dev)
    assert_select "#sub-members", 0
  end

  test "下位グループのメンバーを1ページずつ返し、続きがあれば次の読み込み先を付ける" do
    31.times do |i|
      tenant_user = create_member(@tenant, email: "dev#{i}@example.com", display_name: format("開発%02d", i), role: :member)
      TenantContext.switch(tenant: @tenant) { GroupMember.create!(tenant: @tenant, group: @dev, tenant_user:) }
    end
    login(@admin)

    # 全社の下位は 36人（営業の5人と開発部の31人。田中さんは1人と数える）
    get sub_members_management_group_path(@company, page: 1)
    assert_response :success
    assert_not_includes response.body, "<html"
    assert_select "li:not([data-load-more])", 30
    assert_select "li[data-load-more=?]", sub_members_management_group_path(@company, page: 2)

    get sub_members_management_group_path(@company, page: 2)
    assert_select "li:not([data-load-more])", 6
    assert_select "li[data-load-more]", 0

    # 同じ人が複数の下位グループにいれば1行にまとめ、所属するグループを並べる
    get sub_members_management_group_path(@sales, page: 1)
    assert_select "li", 3
    assert_select "li", text: /田中さん.*第一営業部.*第二営業部/m

    get sub_members_management_group_path(@everyone, page: 1)
    assert_response :not_found
  end

  test "停止中の下位のメンバーは、有効なグループの「下位グループに所属するメンバー」に出さない" do
    TenantContext.switch(tenant: @tenant) { @sales2.suspend!(by: @admin_member) }
    login(@admin)

    get management_group_path(@sales)
    assert_select "#sub-members summary h3", text: "下位グループに所属するメンバー（2人）"
    get sub_members_management_group_path(@sales, page: 1)
    assert_select "li", 2
    assert_select "li", text: /第二営業部|高橋さん/, count: 0

    # 下位が停止中だけになったら欄ごと出さない
    TenantContext.switch(tenant: @tenant) { @sales1.suspend!(by: @admin_member) }
    get management_group_path(@sales)
    assert_select "#sub-members", 0

    # 停止中のグループの詳細は、一緒に止まった下位も含めて停止した時の形で出す
    TenantContext.switch(tenant: @tenant) { [@sales1, @sales2].each { it.reload.reactivate } }
    TenantContext.switch(tenant: @tenant) { @sales.suspend!(by: @admin_member) }
    get management_group_path(@sales)
    assert_select "#sub-members summary h3", text: "下位グループに所属するメンバー（3人）"
  end

  test "利用停止中の人は、グループの詳細・下位のメンバー・メンバーの編集に出さない" do
    TenantContext.switch(tenant: @tenant) do
      @people["山田"].suspend(by: @admin_member)
      @people["鈴木"].suspend(by: @admin_member)
    end
    login(@admin)

    get management_group_path(@sales)
    assert_select "#direct-members h3", text: "所属メンバー（1人）"
    assert_select "#direct-members", text: /山田さん/, count: 0
    # 下位は田中・鈴木・高橋の3人のうち、停止中の鈴木さんを除く
    assert_select "#sub-members summary h3", text: "下位グループに所属するメンバー（2人）"

    get edit_members_management_group_path(@sales)
    assert_select "#direct-members tbody tr", 1
    assert_select "#direct-members", text: /山田さん/, count: 0
  end

  test "詳細ではラベルを名前の下にチップで出し、グループ管理者を先頭に印を付けて並べる" do
    login(@admin)

    get management_group_path(@sales)
    assert_select "#group-header #group-labels li", 2
    assert_select "#group-labels", text: /営業\s*本部/
    assert_select "#direct-members tr:first-child", text: /佐藤さん\s*管理者/
    assert_select "#direct-members tr:last-child", text: /管理者/, count: 0

    # ラベルが無ければ欄ごと出さない
    get management_group_path(@company)
    assert_select "#group-labels", 0
    assert_select "#direct-members", text: /管理者/, count: 0
  end

  test "上位グループは名前の上に階層をたどって表示し、最上位なら出さない" do
    login(@admin)

    get management_group_path(@sales1)
    assert_select "#group-header #group-parent-path", text: /全社\s*›\s*営業本部\s*›/
    assert_select "#group-parent-path a[href=?]", management_group_path(@sales)

    get management_group_path(@company)
    assert_select "#group-parent-path", 0
  end

  test "編集の画面に今の値を出し、上位には自分と下位・「全員」・利用停止中を選べない" do
    login(@admin)
    get edit_management_group_path(@sales)
    assert_response :success

    assert_select "#group-tree a[aria-current=page]", text: "営業本部"
    assert_select "#group-form" do
      assert_select "input[name=?][value=?]", "group[name]", "営業本部"
      assert_select "#group-parent [data-selected-path]", text: /全社/
      assert_select "#parent-dialog label:has(input[checked])", text: "全社"
      # 自分と下位は灰色で出して選べない。開いておくのは最上位と、選ばれている「全社」までの道筋
      assert_equal %w[営業本部 第一営業部 第二営業部],
        css_select("#parent-dialog label:has(input[disabled])").map { it.text.strip }
      assert_select "#parent-dialog label:has(input:not([disabled]))", text: /開発部/
      assert_select "#parent-dialog label", text: /全員|旧企画部/, count: 0

      assert_select "label-input" do |elements|
        assert_includes JSON.parse(elements.first["data-suggestions"]), "プロジェクト"
        assert_select "input#group_label_names[value=?]", "営業, 本部"
      end

      # メンバーはメンバーの編集の画面で変える
      assert_select "#direct-members", 0
      assert_select "input[type=submit][value=?]", "保存する"
      assert_select "a[href=?]", management_group_path(@sales), text: "キャンセル"
    end
  end

  test "メンバーの編集の画面に今のメンバーを、グループ管理者を先に出す" do
    login(@admin)
    get edit_members_management_group_path(@sales)
    assert_response :success

    assert_select "#members-form[action=?]", update_members_management_group_path(@sales)
    assert_select "#members-form" do
      assert_select "#direct-members tbody tr", 2
      assert_select "#direct-members tbody tr:first-child", text: /佐藤さん/
      assert_select "#direct-members tbody tr:first-child input[type=checkbox][name=?][value=leader][checked]",
        "group[members][#{@people["佐藤"].id}]"
      assert_select "#direct-members tbody tr:last-child input[type=checkbox][value=leader]:not([checked])"
      assert_select "#direct-members tbody tr:last-child button", text: "削除"
      assert_select "#add-members"
      assert_select "dialog#member-dialog"
      assert_select "input[type=submit][value=?]", "保存する"
      assert_select "a[href=?]", management_group_path(@sales), text: "キャンセル"
    end
  end

  test "グループを作ると、続けてメンバーの編集の画面に移る。一覧に無いラベルはテナントのラベルに加わる" do
    login(@admin)
    post management_groups_path, params: { group: { name: " 第三営業部 ", parent_id: @sales.id, label_names: "営業、新設 ,営業" } }

    group = TenantContext.switch(tenant: @tenant) { Group.find_by!(name: "第三営業部") }
    assert_redirected_to edit_members_management_group_path(group)
    follow_redirect!
    assert_select "[role=status]", text: /メンバーを追加してください/
    get management_group_path(group)
    assert_select "#group-parent-path", text: /全社\s*›\s*営業本部/
    assert_select "#group-labels li", text: /\A(営業|新設)\z/, count: 2
    TenantContext.switch(tenant: @tenant) { assert GroupLabel.exists?(name: "新設") }
  end

  test "グループの名前・上位・ラベルを変える" do
    login(@admin)
    patch management_group_path(@sales1), params: { group: { name: "法人営業部", parent_id: @dev_hq.id, label_names: "本部" } }
    assert_redirected_to management_group_path(@sales1)

    TenantContext.switch(tenant: @tenant) do
      @sales1.reload
      assert_equal "法人営業部", @sales1.name
      assert_equal @dev_hq, @sales1.parent
      assert_equal ["本部"], @sales1.labels.pluck(:name)
    end

    # 最上位にもできる。ラベルを空にすると外れる
    patch management_group_path(@sales1), params: { group: { name: "法人営業部", parent_id: "", label_names: "" } }
    TenantContext.switch(tenant: @tenant) do
      assert_nil @sales1.reload.parent
      assert_empty @sales1.labels
    end
  end

  test "同じ上位の下に同じ名前の有効なグループがあると保存できず、入力を残して出し直す" do
    login(@admin)
    patch management_group_path(@sales1), params: { group: { name: "第二営業部", parent_id: @sales.id, label_names: "新しいラベル" } }
    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /グループ名が同じ上位グループの中のものと重複しています/
    assert_select "input#group_name[value=?]", "第二営業部"
    assert_select "input#group_label_names[value=?]", "新しいラベル"
    TenantContext.switch(tenant: @tenant) { assert_not GroupLabel.exists?(name: "新しいラベル") }

    # 停止中のグループとは重なってよい
    patch management_group_path(@sales1), params: { group: { name: "旧企画部", parent_id: @company.id, label_names: "" } }
    assert_redirected_to management_group_path(@sales1)
  end

  test "上位に自分の下位・「全員」・利用停止中のグループを指定すると保存できない" do
    login(@admin)
    [@sales1, @everyone, @planning].each do |parent|
      patch management_group_path(@sales), params: { group: { name: "営業本部", parent_id: parent.id, label_names: "" } }
      assert_response :unprocessable_entity
      assert_select "[role=alert]", text: /上位グループには/
    end

    post management_groups_path, params: { group: { name: "新しい部", parent_id: @planning.id, label_names: "" } }
    assert_response :unprocessable_entity
  end

  test "長すぎるラベルはグループの誤りとして出し、何も保存しない" do
    login(@admin)
    post management_groups_path, params: { group: { name: "新しい部", parent_id: "", label_names: "あ" * 101 } }
    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /ラベルは100文字以内/
    TenantContext.switch(tenant: @tenant) { assert_not Group.exists?(name: "新しい部") }
  end

  test "「全員」グループは変えられない" do
    login(@admin)
    patch management_group_path(@everyone), params: { group: { name: "みんな", parent_id: "", label_names: "" } }
    assert_response :not_found
  end

  test "グループの追加は、ツリーの末尾・行ごと・詳細の画面の3か所から作る場所を決めて開く" do
    login(@admin)

    # ツリーの末尾は最上位に作る。どのグループを選んでいても同じ
    get management_groups_path
    assert_select "#new-group[href=?]", new_management_group_path
    get management_group_path(@sales)
    assert_select "#new-group[href=?]", new_management_group_path

    # ツリーの行ごとの「＋」は、その行のグループの下に作る。「全員」の行には無い
    assert_select "#group-tree a[aria-label=?][href=?]", "「第一営業部」の下にグループを追加",
      new_management_group_path(parent_id: @sales1)
    assert_select "#everyone-group a[aria-label]", 0

    # 詳細の画面からは、そのグループの下に作る
    assert_select "#add-child-group[href=?]", new_management_group_path(parent_id: @sales)
    get management_group_path(@everyone)
    assert_select "#add-child-group", 0

    get new_management_group_path(parent_id: @sales1)
    assert_response :success
    assert_select "#group-form" do
      assert_select "input#group_name:not([value])"
      assert_select "#group-parent [data-selected-path]", text: /全社\s*>\s*営業本部\s*>\s*第一営業部/
      assert_select "#parent-dialog label:has(input[checked])", text: "第一営業部"
      # 最上位と、選ばれているグループとその上位を開いておく（第一営業部は下位が無いので開閉しない）。開発本部は閉じておく
      assert_equal %w[全社 営業本部],
        css_select("#parent-dialog details[open] > summary label").map { it.text.strip }
      assert_select "label-input input#group_label_names[value='']"
    end

    get new_management_group_path
    assert_select "#group-parent [data-selected-path]", text: /最上位/
    assert_select "#parent-dialog label:has(input[value=''][checked])", text: "最上位"
  end

  test "「全員」グループは読み取り専用で、所属している人数を出す" do
    login(@admin)
    get management_group_path(@everyone)
    assert_response :success

    assert_select "#group-tree #everyone-group a[aria-current=page]", text: "全員"
    assert_select "#group-detail" do
      assert_select "input, select", 0
      assert_select "p", text: /全員（6人）が自動でメンバーになります/
    end
    assert_select "#sub-members", 0
    assert_select "#edit-group", 0

    get edit_management_group_path(@everyone)
    assert_response :not_found
  end

  test "自分の他のテナントでの所属は、候補にも「全員」の人数にも入れない" do
    # 以前は tenant_users の RLS が、ログインしている人の他のテナントでの所属も見せていた
    other = Tenant.setup!(name: "テナントB")
    TenantContext.switch(tenant: other) do
      TenantUser.create!(tenant: other, user: @admin, display_name: "Bの管理者さん", role: :admin, status: :active)
    end
    post login_path, params: { email: @admin.email, password: PASSWORD }
    post select_tenant_path, params: { tenant_id: @tenant.id }

    get member_candidates_management_group_path(@sales)
    assert_select "li input[type=checkbox]", 6
    assert_select "li", text: /Bの管理者さん/, count: 0
    get management_group_path(@everyone)
    assert_select "p", text: /全員（6人）/
  end

  test "他のテナントのグループと存在しないグループは 404" do
    other = Tenant.setup!(name: "テナントB")
    other_group = TenantContext.switch(tenant: other) { Group.create!(tenant: other, name: "よその部") }
    login(@admin)

    get management_group_path(other_group)
    assert_response :not_found
    get management_group_path(0)
    assert_response :not_found
  end
end
