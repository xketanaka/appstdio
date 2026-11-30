require_relative "base"

class ManagementGroupMembersTest < ManagementGroupsIntegrationTest
  test "メンバーを削除・追加・グループ管理者の切り替えを、まとめて保存する" do
    login(@admin)
    patch update_members_management_group_path(@sales), params: { group: {
      members: { @people["山田"].id => "leader", @people["高橋"].id => "member" },
    } }
    assert_redirected_to management_group_path(@sales)
    follow_redirect!
    assert_select "[role=status]", text: "保存しました。"

    roles = TenantContext.switch(tenant: @tenant) do
      @sales.group_members.includes(:tenant_user).to_h { [it.tenant_user.display_name, it.role] }
    end
    assert_equal({ "山田さん" => "leader", "高橋さん" => "member" }, roles)

    # 行をすべて削除すると members は送られてこない
    patch update_members_management_group_path(@sales)
    TenantContext.switch(tenant: @tenant) { assert_empty @sales.group_members }
  end

  test "グループの編集では、名前などを変えてもメンバーは変わらない" do
    login(@admin)
    patch management_group_path(@sales), params: { group: {
      name: "営業統括本部", parent_id: @company.id, label_names: "", members: { @people["高橋"].id => "member" },
    } }
    assert_redirected_to management_group_path(@sales)
    TenantContext.switch(tenant: @tenant) { assert_equal 2, @sales.group_members.count }
  end

  test "メンバーを保存できなかったときは、送ったメンバーのとおりに出し直す" do
    login(@admin)
    patch update_members_management_group_path(@sales), params: { group: {
      members: { @people["高橋"].id => "leader", @people["山田"].id => "owner" },
    } }
    assert_response :unprocessable_entity
    assert_select "[role=alert]"
    assert_select "#direct-members tbody tr", 2
    assert_select "#direct-members tbody tr", text: /高橋さん/
    assert_select "#direct-members tbody tr:first-child input[type=checkbox][value=leader][checked]"
    TenantContext.switch(tenant: @tenant) { assert_equal 2, @sales.group_members.count }
  end

  test "停止中の人と他のテナントの人はメンバーに足せない" do
    other = Tenant.setup!(name: "テナントB")
    stranger = create_member(other, email: "stranger@example.com", display_name: "よその人", role: :member)
    TenantContext.switch(tenant: @tenant) { @people["高橋"].update!(status: :suspended) }
    login(@admin)

    [@people["高橋"], stranger].each do |tenant_user|
      patch update_members_management_group_path(@sales1), params: { group: { members: { tenant_user.id => "member" } } }
      assert_response :not_found
    end
    TenantContext.switch(tenant: @tenant) { assert_equal 2, @sales1.group_members.count }
  end

  test "メンバーの追加の候補は有効・招待中の人で、名前かメールアドレスで探せる" do
    TenantContext.switch(tenant: @tenant) do
      @people["鈴木"].update!(status: :invited)
      @people["高橋"].update!(status: :suspended)
    end
    login(@admin)

    get member_candidates_management_group_path(@sales)
    assert_response :success
    assert_not_includes response.body, "<html"
    # 管理者さんと、高橋さんを除く4人
    assert_select "li input[type=checkbox]", 5
    assert_select "li", text: /鈴木さん.*招待中/m
    assert_select "li", text: /高橋さん/, count: 0

    get member_candidates_management_group_path(@sales, q: "yamada")
    assert_select "li input[type=checkbox][value=?][data-name=?]", @people["山田"].id.to_s, "山田さん"
    assert_select "li input[type=checkbox]", 1

    get member_candidates_management_group_path(@sales, q: "佐藤")
    assert_select "li input[type=checkbox]", 1

    # LIKE の記号はそのままの文字として探す
    get member_candidates_management_group_path(@sales, q: "%")
    assert_select "li input[type=checkbox]", 0
    assert_select "li", text: "見つかりませんでした。"
  end

  test "メンバーの追加の候補は30人ずつ返し、続きは検索の条件を付けて読み足す" do
    30.times do |i|
      create_member(@tenant, email: "dev#{i}@example.com", display_name: format("開発%02d", i), role: :member)
    end
    login(@admin)

    get member_candidates_management_group_path(@sales, q: "dev")
    assert_select "li input[type=checkbox]", 30
    assert_select "li[data-load-more=?]", member_candidates_management_group_path(@sales, q: "dev", page: 2), count: 0
    get member_candidates_management_group_path(@sales, q: "example")
    assert_select "li[data-load-more=?]", member_candidates_management_group_path(@sales, q: "example", page: 2)
    get member_candidates_management_group_path(@sales, q: "example", page: 2)
    assert_select "li input[type=checkbox]", 6
    assert_select "li", text: "見つかりませんでした。", count: 0
  end
end
