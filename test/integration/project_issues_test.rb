require "test_helper"

# プロジェクトの課題の画面（doc/issues.md の「課題の画面」）
class ProjectIssuesTest < ActionDispatch::IntegrationTest
  # 「新製品開発」の管理者は佐藤さん、山田さんと鈴木さんはメンバー。高橋さんは参加していない
  setup do
    @tenant = Tenant.setup!(name: "テナントA")
    @admin = create_member(@tenant, email: "admin@example.com", display_name: "管理者さん", role: :admin)
    @sato = create_member(@tenant, email: "sato@example.com", display_name: "佐藤さん", role: :member)
    @yamada = create_member(@tenant, email: "yamada@example.com", display_name: "山田さん", role: :member)
    @suzuki = create_member(@tenant, email: "suzuki@example.com", display_name: "鈴木さん", role: :member)
    @takahashi = create_member(@tenant, email: "takahashi@example.com", display_name: "高橋さん", role: :member)
    in_tenant do
      TenantSetting.find_by!(tenant: @tenant).update!(projects_enabled: true)
      @project = Project.build(tenant: @tenant).tap { it.save_with(name: "新製品開発", label_names: []) }
      GroupMember.create!(tenant: @tenant, group: @project.group, tenant_user: @sato, role: :leader)
      GroupMember.create!(tenant: @tenant, group: @project.group, tenant_user: @yamada)
      GroupMember.create!(tenant: @tenant, group: @project.group, tenant_user: @suzuki)
    end
  end

  teardown do
    TenantContext.clear
  end

  def in_tenant(&) = TenantContext.switch(tenant: @tenant, &)

  def status(name) = in_tenant { Issues::Status.find_by!(name:) }

  def priority(name) = in_tenant { Issues::Priority.find_by!(name:) }

  # RLS があるので、関連もテナントのコンテキストの中で読んでおく
  def issue(number) = in_tenant { @project.issues.includes(:status, :priority, :assignee, :author).find_by!(number:) }

  def create_issue(title, **attributes)
    post project_issues_path(@project), params: { issues_issue: { title:, **attributes } }
    assert_response :redirect
    in_tenant { @project.issues.order(:number).last }
  end

  test "課題を作ると、番号を振り、初期ステータスと既定の優先度で始まる。本文は Markdown で出す" do
    login(@yamada)
    get project_path(@project)
    assert_select "#rail-issues[href=?]", project_issues_path(@project)

    get new_project_issue_path(@project)
    assert_select "#issues_issue_status_id option[selected]", text: "未着手"
    assert_select "#issues_issue_priority_id option[selected]", text: "通常"
    assert_equal ["未設定", "佐藤さん", "山田さん", "鈴木さん"], css_select("#issues_issue_assignee_id option").map(&:text)

    description = "## 手順\n1行目\n2行目 https://example.com\n\n<script>alert(1)</script>"
    post project_issues_path(@project), params: { issues_issue: { title: " 画面が崩れる ", description:, assignee_id: @sato.id } }
    first = issue(1)
    assert_redirected_to project_issue_path(@project, 1)
    assert_equal ["画面が崩れる", "未着手", "通常", @sato, @yamada], [first.title, first.status.name, first.priority.name, first.assignee, first.author]

    follow_redirect!
    assert_select "[role=status]", text: "#1 を追加しました。"
    assert_select "#issue-title", text: /#1\s+画面が崩れる/
    assert_select "#issue-description h2", text: "手順"
    assert_select "#issue-description br"
    assert_select "#issue-description a[href='https://example.com']"
    assert_select "#issue-description script", count: 0

    assert_equal 2, create_issue("ボタンが押せない").number
  end

  test "編集で、ステータス・優先度・担当者・期日を変える。一覧に無いもの・候補でない人は選べない" do
    login(@yamada)
    target = create_issue("画面が崩れる")

    patch project_issue_path(@project, target),
      params: { issues_issue: { status_id: status("対応中").id, priority_id: priority("高").id, assignee_id: @suzuki.id, due_on: "2027-01-15" } }
    assert_redirected_to project_issue_path(@project, target)
    follow_redirect!
    assert_select "#issue-fields", text: /対応中.*高.*鈴木さん.*2027\/01\/15/m
    assert_select "#issue-record dd", text: "山田さん"
    assert_select "side-resizer [role=separator][aria-label=?]", "右の列の幅"

    in_tenant { @project.remove_issue_status(@project.project_issue_statuses.find_by!(status: status("対応済み"))) }
    patch project_issue_path(@project, target), params: { issues_issue: { status_id: status("対応済み").id } }
    assert_response :unprocessable_entity
    patch project_issue_path(@project, target), params: { issues_issue: { assignee_id: @takahashi.id } }
    assert_response :unprocessable_entity
    assert_equal "対応中", issue(target.number).status.name
  end

  test "2列目で、未完了・自分の担当・すべてを切り替える" do
    login(@yamada)
    create_issue("自分の担当", assignee_id: @yamada.id)
    create_issue("ほかの人の担当", assignee_id: @suzuki.id)
    create_issue("終わったもの", assignee_id: @yamada.id, status_id: status("完了").id)

    get project_issues_path(@project)
    assert_select "#side-pane a[aria-current=page]", text: "未完了"
    assert_equal ["ほかの人の担当", "自分の担当"], css_select("#issues tbody th a").map(&:text)
    assert_equal %w[番号 タイトル ステータス 優先度 担当者 期日 作成日時 更新日時], css_select("#issues thead th").map(&:text)
    assert_select "#issues tbody tr:first-child td a[href=?]", project_issue_path(@project, 2), text: "#2"

    get project_issues_path(@project, view: "mine")
    assert_equal ["自分の担当"], css_select("#issues tbody th a").map(&:text)

    get project_issues_path(@project, view: "all")
    assert_equal ["終わったもの", "ほかの人の担当", "自分の担当"], css_select("#issues tbody th a").map(&:text)
  end

  test "消した課題の番号は使い回さない" do
    login(@sato)
    first = create_issue("1件目")
    delete project_issue_path(@project, first)
    assert_redirected_to project_issues_path(@project)

    assert_equal 2, create_issue("2件目").number
    get project_issue_path(@project, 1)
    assert_response :not_found
  end

  test "削除できるのは、プロジェクト管理者・テナントの管理者と、組織で許していれば作った人" do
    login(@yamada)
    own = create_issue("山田さんの課題")
    login(@suzuki)
    others = create_issue("鈴木さんの課題")

    login(@yamada)
    get project_issue_path(@project, others)
    assert_select "#delete-issue", count: 0
    delete project_issue_path(@project, others)
    assert_response :not_found

    in_tenant { Issues::Setting.find_by!(tenant: @tenant).update!(author_can_delete: false) }
    get project_issue_path(@project, own)
    assert_select "#delete-issue", count: 0
    delete project_issue_path(@project, own)
    assert_response :not_found

    in_tenant { Issues::Setting.find_by!(tenant: @tenant).update!(author_can_delete: true) }
    get project_issue_path(@project, own)
    assert_select "#delete-issue-dialog button", text: "削除する"
    delete project_issue_path(@project, own)
    assert_redirected_to project_issues_path(@project)

    login(@sato)
    delete project_issue_path(@project, others)
    assert_redirected_to project_issues_path(@project)
  end

  test "社内に公開のプロジェクトは、参加していない人も課題を作れ、担当者の候補はテナントの全員でメンバーが先" do
    in_tenant { @project.update_settings(visibility: "internal") }
    login(@takahashi)

    get new_project_issue_path(@project)
    assert_equal ["未設定", "佐藤さん", "山田さん", "鈴木さん", "管理者さん", "高橋さん"], css_select("#issues_issue_assignee_id option").map(&:text)
    assert_equal 1, create_issue("社外からの問い合わせ", assignee_id: @takahashi.id).number
  end

  test "参加していない private のプロジェクトの課題は開けない" do
    login(@sato)
    create_issue("画面が崩れる")

    login(@takahashi)
    get project_issues_path(@project)
    assert_response :not_found
    get project_issue_path(@project, 1)
    assert_response :not_found
  end

  test "課題管理を使わないプロジェクトでは、帯に出さず、画面も開けない" do
    in_tenant { @project.update_settings(visibility: "private", issues_enabled: false) }
    login(@sato)

    get project_path(@project)
    assert_select "#rail-issues", count: 0
    get project_issues_path(@project)
    assert_response :not_found
    post project_issues_path(@project), params: { issues_issue: { title: "画面が崩れる" } }
    assert_response :not_found
  end
end
