require "test_helper"

# 課題管理設定（テナントの管理者）と、プロジェクトの「設定」のステータス・優先度の一覧（プロジェクト管理者）
class IssueSettingsTest < ActionDispatch::IntegrationTest
  # プロジェクト機能を利用する。「新製品開発」の管理者は佐藤さん、山田さんはメンバー
  setup do
    @tenant = Tenant.setup!(name: "テナントA")
    @admin = create_member(@tenant, email: "admin@example.com", display_name: "管理者さん", role: :admin)
    @sato = create_member(@tenant, email: "sato@example.com", display_name: "佐藤さん", role: :member)
    @yamada = create_member(@tenant, email: "yamada@example.com", display_name: "山田さん", role: :member)
    in_tenant do
      TenantSetting.find_by!(tenant: @tenant).update!(projects_enabled: true)
      @project = Project.build(tenant: @tenant).tap { it.save_with(name: "新製品開発", label_names: []) }
      @other = Project.build(tenant: @tenant).tap { it.save_with(name: "社内改善", label_names: []) }
      GroupMember.create!(tenant: @tenant, group: @project.group, tenant_user: @sato, role: :leader)
      GroupMember.create!(tenant: @tenant, group: @project.group, tenant_user: @yamada)
    end
  end

  teardown do
    TenantContext.clear
  end

  def in_tenant(&) = TenantContext.switch(tenant: @tenant, &)

  def status(name) = in_tenant { Issues::Status.find_by!(name:) }

  def project_status(name) = in_tenant { @project.project_issue_statuses.joins(:status).find_by!(issues_statuses: { name: }) }

  def project_status_names = in_tenant { @project.project_issue_statuses.reload.map(&:name) }

  def priority(name) = in_tenant { Issues::Priority.find_by!(name:) }

  def project_priority(name) = in_tenant { @project.project_issue_priorities.joins(:priority).find_by!(issues_priorities: { name: }) }

  def project_priority_names = in_tenant { @project.project_issue_priorities.reload.map(&:name) }

  describe "課題管理設定" do
    test "ステータスと優先度を、使っているプロジェクト数や既定と一緒に並べる" do
      login(@admin)
      get management_issue_settings_path

      assert_select "#side-pane a[aria-current=page]", text: "課題管理設定"
      cells = css_select("#issue-statuses tr").first.css("td").first(2).map { it.text.squish }
      assert_equal ["未着手 分類：未着手 新しいプロジェクトで使う", "2プロジェクトで使用"], cells
      cells = css_select("#issue-priorities tr")[1].css("td").first(2).map { it.text.squish }
      assert_equal ["通常 新しいプロジェクトで使う デフォルト", "2プロジェクトで使用"], cells
    end

    test "ステータスを足し、カテゴリも直せる。使われていないものだけ消せる" do
      login(@admin)
      post management_issue_statuses_path,
        params: { issues_status: { name: "保留", category: "in_progress", description: "外部の返事待ち", used_by_new_projects: "0" } }
      assert_redirected_to management_issue_settings_path
      hold = status("保留")
      assert_equal %w[in_progress 外部の返事待ち], [hold.category, hold.description]
      assert_equal "保留", in_tenant { Issues::Status.ordered.last.name }

      patch management_issue_status_path(hold), params: { issues_status: { category: "open" } }
      assert_equal "open", status("保留").category

      get edit_management_issue_status_path(hold)
      assert_select "#destroy-issue-status"
      delete management_issue_status_path(hold)
      assert_not in_tenant { Issues::Status.exists?(hold.id) }

      delete management_issue_status_path(status("完了"))
      assert_redirected_to confirm_destroy_management_issue_status_path(status("完了"))
      assert in_tenant { Issues::Status.exists?(name: "完了") }, "プロジェクトが使っているものは、代わりを選ぶまで消さない"
    end

    test "プロジェクトが使っているステータスを消すときは、プロジェクトごとの課題の件数を見せ、どこでも使える移す先だけを選ばせる" do
      in_tenant do
        Issues::Issue.build_in(@project, author: @sato).tap { it.assign_attributes(title: "1件目", status_id: status("対応中").id) }.create_numbered
        @other.remove_issue_status(@other.project_issue_statuses.find_by!(status: status("対応済み")))
      end
      login(@admin)

      delete management_issue_status_path(status("対応中"))
      follow_redirect!
      rows = css_select("#move-issues-usages tbody tr").map { |tr| tr.css("td").map { it.text.strip } }
      assert_equal [%w[新製品開発 1 0], %w[社内改善 0 0]], rows
      assert_equal %w[未着手 完了], css_select("#to_id option").map(&:text), "社内改善が使っていない対応済みは選べない"

      delete management_issue_status_path(status("対応中")), params: { to_id: status("対応済み").id }
      assert_redirected_to confirm_destroy_management_issue_status_path(status("対応中"))

      delete management_issue_status_path(status("対応中")), params: { to_id: status("完了").id }
      assert_redirected_to management_issue_settings_path
      assert_equal %w[未着手 対応済み 完了], project_status_names
      assert_equal "完了", in_tenant { @project.issues.first.status.name }
    end

    test "どのプロジェクトでも使える移す先が無ければ、選ぶ欄を出さずに理由を出す" do
      in_tenant do
        @other.remove_issue_status(@other.project_issue_statuses.find_by!(status: status("対応済み")))
        @other.remove_issue_status(@other.project_issue_statuses.find_by!(status: status("完了")))
        @project.make_initial_issue_status!(@project.project_issue_statuses.find_by!(status: status("対応済み")))
        @project.remove_issue_status(@project.project_issue_statuses.find_by!(status: status("未着手")))
      end
      login(@admin)

      get confirm_destroy_management_issue_status_path(status("対応中"))
      assert_select "#move-issues-no-choices"
      assert_select "#move-issues-form", count: 0
    end

    test "名前が重なると 422 で出し直す" do
      login(@admin)
      post management_issue_statuses_path, params: { issues_status: { name: "完了", category: "closed" } }

      assert_response :unprocessable_entity
      assert_select "[role=alert]", text: /名前/
    end

    test "優先度を並べ替え、既定を替える。既定のものと、プロジェクトが使っているものは消せない" do
      login(@admin)
      low = priority("低")
      normal = priority("通常")

      patch move_management_issue_priority_path(low), params: { direction: "up" }
      assert_equal %w[高 低 通常], in_tenant { Issues::Priority.ordered.pluck(:name) }

      delete management_issue_priority_path(normal)
      assert_response :not_found

      patch make_default_management_issue_priority_path(low)
      assert in_tenant { low.reload.selected_by_default? }
      get edit_management_issue_priority_path(normal)
      assert_select "#destroy-issue-priority"
      delete management_issue_priority_path(normal)
      assert_redirected_to confirm_destroy_management_issue_priority_path(normal)
      assert in_tenant { Issues::Priority.exists?(normal.id) }
      follow_redirect!
      assert_equal %w[高 低], css_select("#to_id option").map(&:text)
      delete management_issue_priority_path(normal), params: { to_id: low.id }
      assert_not in_tenant { Issues::Priority.exists?(normal.id) }
      assert_equal "低", in_tenant { @project.project_issue_priorities.find_by!(selected_by_default: true).name },
        "既定だった優先度は、移す先が既定になる"

      post management_issue_priorities_path, params: { issues_priority: { name: "至急", used_by_new_projects: "0" } }
      urgent = priority("至急")
      assert_not urgent.used_by_new_projects?
      get edit_management_issue_priority_path(urgent)
      assert_select "#destroy-issue-priority"
      delete management_issue_priority_path(urgent)
      assert_not in_tenant { Issues::Priority.exists?(urgent.id) }
    end

    test "テナントの管理者だけが開け、プロジェクト機能を利用しないあいだは開けない" do
      login(@sato)
      get management_issue_settings_path
      assert_response :not_found

      login(@admin)
      in_tenant { TenantSetting.find_by!(tenant: @tenant).update!(projects_enabled: false) }
      get management_issue_settings_path
      assert_response :not_found
    end
  end

  describe "プロジェクトのステータスの一覧" do
    test "プロジェクト管理者は、並べ替え・初期ステータスの切り替え・外す・足すができる" do
      login(@sato)
      get project_settings_path(@project)
      assert_select "#project-statuses tr", count: 4
      assert_select "#project-statuses tr", text: /未着手.*初期ステータス/m

      patch move_project_project_issue_status_path(@project, project_status("完了")), params: { direction: "up" }
      assert_equal %w[未着手 対応中 完了 対応済み], project_status_names

      patch make_initial_project_project_issue_status_path(@project, project_status("対応中"))
      assert project_status("対応中").initial?

      delete project_project_issue_status_path(@project, project_status("対応中"))
      assert_equal "初期ステータスは外せません。別のステータスを初期ステータスにしてから外してください。", flash[:alert]
      delete project_project_issue_status_path(@project, project_status("未着手"))
      assert_equal %w[対応中 完了 対応済み], project_status_names

      get project_settings_path(@project)
      assert_select "#add-status-dialog option", text: "未着手（未着手）"
      assert_select "#add-status-mode-existing[checked]"
      post project_project_issue_statuses_path(@project), params: { mode: "existing", status_id: status("未着手").id }
      assert_equal %w[対応中 完了 対応済み 未着手], project_status_names
    end

    test "プールに足せるものが無ければ、ダイアログは新しく登録するほうだけを出す" do
      login(@sato)
      get project_settings_path(@project)

      assert_select "#add-status-mode-existing", count: 0
      assert_select "#add-status-mode-new[checked]"
      assert_select "#add-status-dialog[data-show-on-load]", count: 0
    end

    test "新しいステータスを登録できなければ、入力と誤りをダイアログに残して開いたまま出し直す" do
      login(@sato)
      post project_project_issue_statuses_path(@project), params: { mode: "new", issues_status: { name: "完了", category: "closed" } }

      assert_response :unprocessable_entity
      assert_select "#add-status-dialog[data-show-on-load]" do
        assert_select "[role=alert]", text: /名前/
        assert_select "#add-status-mode-new[checked]"
        assert_select "input[name='issues_status[name]'][value=?]", "完了"
      end
      assert_equal %w[未着手 対応中 対応済み 完了], project_status_names
    end

    test "新しいステータスをプールに作って一覧に足し、このプロジェクトだけが使っている間は直せる" do
      login(@sato)
      post project_project_issue_statuses_path(@project), params: { mode: "new", issues_status: { name: "保留", category: "in_progress" } }
      assert_redirected_to project_settings_path(@project, anchor: "project-statuses")
      hold = status("保留")
      assert_equal "保留", project_status_names.last

      patch project_issue_status_path(@project, hold), params: { issues_status: { name: "保留中", category: "closed" } }
      hold = in_tenant { hold.reload }
      assert_equal %w[保留中 in_progress], [hold.name, hold.category], "カテゴリは変えられない"

      in_tenant { @other.add_issue_status!(hold) }
      get edit_project_issue_status_path(@project, hold)
      assert_redirected_to project_settings_path(@project, anchor: "project-statuses")
      assert_equal "ほかのプロジェクトでも使っているステータスは編集できません。テナントの管理者に依頼してください。", flash[:alert],
        "ほかのプロジェクトも使い始めたら、テナントの管理者だけが直せる"
      patch project_issue_status_path(@project, hold), params: { issues_status: { name: "保留2" } }
      assert_equal "保留中", status("保留中").name
    end

    test "行のメニューには、できない操作も出す。初期ステータスにするは押せなくし、編集・外すは押した後に理由を知らせる" do
      login(@sato)
      get project_settings_path(@project)

      initial_row = css_select("#project-statuses tr").first
      assert_equal "初期ステータスにする", initial_row.at_css("button[disabled]")&.text
      assert initial_row.at_css("a[href='#{edit_project_issue_status_path(@project, status('未着手'))}']")
      assert initial_row.at_css("form[action='#{project_project_issue_status_path(@project, project_status('未着手'))}']")

      get edit_project_issue_status_path(@project, status("完了"))
      assert_redirected_to project_settings_path(@project, anchor: "project-statuses")

      get edit_project_issue_status_path(@project, in_tenant { Issues::Status.create!(tenant: @tenant, name: "保留", category: "open", position: 9) })
      assert_response :not_found, "一覧に無いステータスは開けない"
    end

    test "このプロジェクトだけが使っているステータスは、プールから消せる" do
      login(@sato)
      post project_project_issue_statuses_path(@project), params: { mode: "new", issues_status: { name: "保留", category: "in_progress" } }
      hold = status("保留")

      delete project_issue_status_path(@project, hold)
      assert_not in_tenant { Issues::Status.exists?(hold.id) }
      assert_equal %w[未着手 対応中 対応済み 完了], project_status_names
    end

    test "メンバーは開けない" do
      login(@yamada)
      get project_settings_path(@project)
      assert_response :not_found
      post project_project_issue_statuses_path(@project), params: { status_id: status("未着手").id }
      assert_response :not_found
      post project_project_issue_statuses_path(@project), params: { mode: "new", issues_status: { name: "保留", category: "open" } }
      assert_response :not_found
      patch make_default_project_project_issue_priority_path(@project, project_priority("高"))
      assert_response :not_found
    end
  end

  describe "プロジェクトの優先度の一覧" do
    test "プロジェクト管理者は、並べ替え・既定の切り替え・外す・足すができる" do
      login(@sato)
      get project_settings_path(@project)
      assert_select "#project-priorities tr", count: 3
      assert_select "#issue-settings", text: "課題管理設定"
      assert_select "#project-priorities tr", text: /通常\s+デフォルト/

      patch move_project_project_issue_priority_path(@project, project_priority("低")), params: { direction: "up" }
      assert_equal %w[高 低 通常], project_priority_names

      delete project_project_issue_priority_path(@project, project_priority("通常"))
      assert_equal "デフォルトの優先度は外せません。別の優先度をデフォルトにしてから外してください。", flash[:alert]
      patch make_default_project_project_issue_priority_path(@project, project_priority("高"))
      assert project_priority("高").selected_by_default?
      delete project_project_issue_priority_path(@project, project_priority("通常"))
      assert_equal %w[高 低], project_priority_names
      assert_equal %w[高 通常 低], in_tenant { @other.project_issue_priorities.map(&:name) }, "ほかのプロジェクトは変わらない"

      get project_settings_path(@project)
      assert_select "#add-priority-dialog option", text: "通常"
      post project_project_issue_priorities_path(@project), params: { priority_id: priority("通常").id }
      assert_equal %w[高 低 通常], project_priority_names
    end

    test "優先度はプールから選ぶだけで、プロジェクトからは作れない。足せるものが無ければ、ダイアログはその旨だけを出す" do
      login(@sato)
      get project_settings_path(@project)

      assert_select "#add-priority-dialog" do
        assert_select "form", count: 0
        assert_select "p", text: /追加できる優先度はありません/
      end
      assert_select "#project-priorities a", text: "編集", count: 0
    end
  end

  describe "課題が使っているものを外す・消す" do
    def create_issue(title, **attributes)
      in_tenant do
        Issues::Issue.build_in(@project, author: @sato).tap { it.assign_attributes(title:, **attributes) }.create_numbered
      end
    end

    def issue_statuses = in_tenant { @project.issues.order(:number).includes(:status).map { it.status.name } }

    test "課題が使っているステータスを外すと、移す先を選ぶ画面に移り、選ぶと課題を移して外す" do
      create_issue("1件目", status_id: status("対応中").id)
      create_issue("2件目", status_id: status("対応中").id)
      create_issue("3件目")
      login(@sato)

      delete project_project_issue_status_path(@project, project_status("対応中"))
      assert_redirected_to confirm_destroy_project_project_issue_status_path(@project, project_status("対応中"))
      assert_equal %w[未着手 対応中 対応済み 完了], project_status_names, "まだ外さない"

      follow_redirect!
      assert_select "#move-issues-message", text: /「対応中」の課題が 2 件（うちクローズ 0 件）あります/
      assert_equal %w[未着手 対応済み 完了], css_select("#to_id option").map(&:text)

      delete project_project_issue_status_path(@project, project_status("対応中")), params: { to_id: status("対応中").id }
      assert_redirected_to confirm_destroy_project_project_issue_status_path(@project, project_status("対応中")),
        "外すもの自身へは移せない"

      delete project_project_issue_status_path(@project, project_status("対応中")), params: { to_id: status("対応済み").id }
      assert_redirected_to project_settings_path(@project, anchor: "project-statuses")
      assert_equal %w[未着手 対応済み 完了], project_status_names
      assert_equal %w[対応済み 対応済み 未着手], issue_statuses
    end

    test "課題が使っている優先度を外すときも、クローズした課題の件数を見せて移す先を選ぶ" do
      create_issue("1件目", priority_id: priority("高").id)
      create_issue("2件目", priority_id: priority("高").id, status_id: status("完了").id)
      login(@sato)

      delete project_project_issue_priority_path(@project, project_priority("高"))
      assert_redirected_to confirm_destroy_project_project_issue_priority_path(@project, project_priority("高"))
      follow_redirect!
      assert_select "#move-issues-message", text: /課題が 2 件（うちクローズ 1 件）あります/
      assert_equal %w[通常 低], css_select("#to_id option").map(&:text)

      delete project_project_issue_priority_path(@project, project_priority("高")), params: { to_id: priority("低").id }
      assert_equal %w[通常 低], project_priority_names
      assert_equal %w[低 低], in_tenant { @project.issues.includes(:priority).map { it.priority.name } }
    end

    test "このプロジェクトだけが使うステータスをプールから消すときも、課題を移してから消す" do
      login(@sato)
      post project_project_issue_statuses_path(@project), params: { mode: "new", issues_status: { name: "保留", category: "in_progress" } }
      hold = status("保留")
      create_issue("1件目", status_id: hold.id)

      delete project_issue_status_path(@project, hold)
      assert_redirected_to confirm_destroy_project_issue_status_path(@project, hold)
      delete project_issue_status_path(@project, hold), params: { to_id: status("完了").id }
      assert_redirected_to project_settings_path(@project, anchor: "project-statuses")
      assert_not in_tenant { Issues::Status.exists?(hold.id) }
      assert_equal %w[完了], issue_statuses
    end

    test "課題が使っていなければ、移す先を聞かずに外す" do
      create_issue("1件目")
      login(@sato)

      delete project_project_issue_status_path(@project, project_status("対応中"))
      assert_redirected_to project_settings_path(@project, anchor: "project-statuses")
      assert_equal %w[未着手 対応済み 完了], project_status_names
    end
  end

  describe "課題管理を使うか" do
    test "プロジェクトで使わないにすると、課題管理設定を出さず、その操作もできない。使うに戻すと元のとおり" do
      login(@sato)
      patch project_settings_path(@project), params: { project: { visibility: "private", drive_enabled: "1", issues_enabled: "0" } }
      assert_not in_tenant { @project.reload.issues_enabled? }

      follow_redirect!
      assert_select "#project-issues input[type=checkbox]:not([checked])"
      assert_select "#issue-settings", count: 0
      assert_select "#project-statuses", count: 0
      post project_project_issue_statuses_path(@project), params: { status_id: status("未着手").id }
      assert_response :not_found
      patch make_default_project_project_issue_priority_path(@project, project_priority("高"))
      assert_response :not_found
      get edit_project_issue_status_path(@project, status("未着手"))
      assert_response :not_found

      patch project_settings_path(@project), params: { project: { visibility: "private", drive_enabled: "1", issues_enabled: "1" } }
      follow_redirect!
      assert_select "#project-statuses tr", count: 4
    end

    test "組織で利用しないときは、プロジェクトの設定に欄を出さず、保存しても値を変えない" do
      in_tenant { Issues::Setting.find_by!(tenant: @tenant).update!(enabled: false) }
      login(@sato)

      get project_settings_path(@project)
      assert_select "#project-issues", count: 0
      assert_select "#issue-settings", count: 0

      patch project_settings_path(@project), params: { project: { visibility: "private", drive_enabled: "1" } }
      assert in_tenant { @project.reload.issues_enabled? }
      post project_project_issue_statuses_path(@project), params: { status_id: status("未着手").id }
      assert_response :not_found
    end
  end
end
