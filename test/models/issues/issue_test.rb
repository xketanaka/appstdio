require "test_helper"

class Issues::IssueTest < ActiveSupport::TestCase
  setup do
    @tenant = Tenant.setup!(name: "テナントA")
    TenantContext.apply(tenant: @tenant)
    @leader = create_user("leader", "リーダー")
    @member = create_user("member", "メンバー")
    @outsider = create_user("outsider", "部外者")
    @project = Project.build(tenant: @tenant).tap { assert it.save_with(name: "新製品開発", label_names: []) }
    GroupMember.create!(tenant: @tenant, group: @project.group, tenant_user: @leader, role: :leader)
    GroupMember.create!(tenant: @tenant, group: @project.group, tenant_user: @member)
  end

  teardown do
    TenantContext.clear
  end

  def create_user(key, name)
    TenantUser.create!(tenant: @tenant, user: User.create!(email: "#{key}@example.com", password: "password1234"),
      display_name: name, role: :member, status: :active)
  end

  def create_issue(title, author: @member, **attributes)
    Issues::Issue.build_in(@project, author:).tap { it.assign_attributes(title:, **attributes) }.tap { assert it.create_numbered }
  end

  def status(name) = Issues::Status.find_by!(name:)
  def priority(name) = Issues::Priority.find_by!(name:)

  test "作ると、プロジェクトの初期ステータスと既定の優先度で始まり、番号はプロジェクトごとに振る" do
    first = create_issue("1件目")
    assert_equal [1, "未着手", "通常"], [first.number, first.status.name, first.priority.name]

    other = Project.build(tenant: @tenant).tap { assert it.save_with(name: "社内改善", label_names: []) }
    assert_equal 1, Issues::Issue.build_in(other, author: @member).tap { it.title = "別" }.tap(&:create_numbered).number
    assert_equal 2, create_issue("2件目").number
  end

  test "消した課題の番号は使い回さない" do
    create_issue("1件目")
    create_issue("2件目").destroy!

    assert_equal 3, create_issue("3件目").number
  end

  test "保存できないときは番号を進めない" do
    issue = Issues::Issue.build_in(@project, author: @member)

    assert_not issue.create_numbered
    assert_equal 1, @project.reload.next_issue_number
  end

  test "ステータス・優先度はプロジェクトの一覧にあるものだけ。外されたものは、変えない限りそのまま直せる" do
    issue = create_issue("1件目", status: status("対応済み"))
    @project.project_issue_statuses.find_by!(status: status("対応済み")).destroy!

    issue.title = "直した"
    assert issue.save

    issue.status = status("完了")
    assert issue.valid?
    issue.status = Issues::Status.create!(tenant: @tenant, name: "保留", category: "in_progress", position: 9)
    assert_not issue.valid?, "変えた先は一覧にあるものだけ"

    @project.remove_issue_priority(@project.project_issue_priorities.find_by!(priority: priority("低")))
    issue.reload.priority = priority("低")
    assert_not issue.valid?
  end

  test "担当者はプロジェクトを使える人だけ。private ならメンバー、internal ならテナントの全員" do
    issue = create_issue("1件目")
    issue.assignee = @outsider
    assert_not issue.valid?

    @project.update!(visibility: "internal")
    assert issue.reload.tap { it.assignee = @outsider }.valid?
    assert_equal [@member, @leader].map(&:id).sort, @project.assignee_candidates.first(2).map(&:id).sort, "メンバーを先に並べる"
  end

  test "消せるのは、プロジェクト管理者と、組織で許していれば作った人" do
    other = create_user("other", "別のメンバー")
    GroupMember.create!(tenant: @tenant, group: @project.group, tenant_user: other)
    issue = create_issue("1件目", author: @member)

    assert issue.deletable_by?(@leader)
    assert issue.deletable_by?(@member)
    assert_not issue.deletable_by?(other)

    @tenant.issues_setting.update!(author_can_delete: false)
    assert_not issue.reload.deletable_by?(@member)
    assert issue.deletable_by?(@leader)
  end

  test "課題が使っているステータスは、一覧の別のステータスへ移してからでないと外せない" do
    issue = create_issue("1件目", status: status("対応中"))
    row = @project.project_issue_statuses.find_by!(status: status("対応中"))

    assert_not @project.remove_issue_status(row)
    assert_not @project.remove_issue_status(row, to: status("対応中")), "外すもの自身へは移せない"
    @project.remove_issue_status(@project.project_issue_statuses.find_by!(status: status("完了")))
    assert_not @project.remove_issue_status(row, to: status("完了")), "一覧に無いものへは移せない"
    assert_equal "対応中", issue.reload.status.name

    assert @project.remove_issue_status(row, to: status("対応済み"))
    assert_equal "対応済み", issue.reload.status.name
    assert_not @project.project_issue_statuses.exists?(status: status("対応中"))
  end

  test "課題が使っている優先度も、一覧の別の優先度へ移してから外す" do
    issue = create_issue("1件目", priority: priority("高"))
    row = @project.project_issue_priorities.find_by!(priority: priority("高"))

    assert_not @project.remove_issue_priority(row)
    assert @project.remove_issue_priority(row, to: priority("低"))
    assert_equal "低", issue.reload.priority.name
  end

  test "移し替えでは、課題の更新日時を変えない" do
    issue = create_issue("1件目", status: status("対応中"), priority: priority("高"))
    updated_at = issue.updated_at

    travel 1.hour do
      @project.remove_issue_status(@project.project_issue_statuses.find_by!(status: status("対応中")), to: status("完了"))
      @project.remove_issue_priority(@project.project_issue_priorities.find_by!(priority: priority("高")), to: priority("低"))
    end

    assert_equal [status("完了"), priority("低"), updated_at], issue.reload.then { [it.status, it.priority, it.updated_at] }
  end

  test "プールから消すときの移す先は、使っているすべてのプロジェクトの一覧にあるものだけ" do
    other = Project.build(tenant: @tenant).tap { assert it.save_with(name: "社内改善", label_names: []) }
    other.remove_issue_status(other.project_issue_statuses.find_by!(status: status("対応済み")))

    assert_equal %w[対応中 完了], status("未着手").replacement_candidates.ordered.pluck(:name)
    assert_not status("未着手").destroy_replacing_with(status("対応済み"))
    assert_not status("未着手").destroy_replacing_with(nil)
    assert Issues::Status.exists?(name: "未着手")
  end

  test "プールから消すと、各プロジェクトの一覧から外して初期の印を移し、クローズした課題も含めて移す" do
    other = Project.build(tenant: @tenant).tap { assert it.save_with(name: "社内改善", label_names: []) }
    hold = Issues::Status.create!(tenant: @tenant, name: "見送り", category: "closed", position: 9)
    @project.add_issue_status!(hold)
    other.add_issue_status!(hold)
    open_issue = create_issue("1件目")
    closed_issue = create_issue("2件目").tap { it.update!(status: hold) }

    assert_equal({ @project.id => [1, 0] }, status("未着手").issue_counts_by_project)
    assert_equal({ @project.id => [0, 1] }, hold.issue_counts_by_project)

    assert status("未着手").destroy_replacing_with(status("対応中"))
    assert hold.destroy_replacing_with(status("完了"))

    assert_equal %w[対応中 対応済み 完了], @project.project_issue_statuses.ordered.map(&:name)
    assert_equal "対応中", @project.project_issue_statuses.find_by!(initial: true).name
    assert_equal "対応中", other.project_issue_statuses.find_by!(initial: true).name
    assert_equal %w[対応中 完了], [open_issue, closed_issue].map { it.reload.status.name }
  end

  test "優先度をプールから消すときも、各プロジェクトの既定の印を移す" do
    issue = create_issue("1件目")
    priority("高").make_default!

    assert priority("通常").destroy_replacing_with(priority("低"))

    assert_equal "低", issue.reload.priority.name
    assert_equal %w[高 低], @project.project_issue_priorities.ordered.map(&:name)
    assert_equal "低", @project.project_issue_priorities.find_by!(selected_by_default: true).name
  end
end
