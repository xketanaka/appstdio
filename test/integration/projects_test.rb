require "test_helper"

class ProjectsTest < ActionDispatch::IntegrationTest
  # プロジェクト機能を利用する。佐藤さんは「新製品開発」（プロジェクト管理者）と「社内改善」、
  # 利用停止中の「旧基盤」に参加。山田さんは「新製品開発」だけ。管理者さんはどれにも参加していない
  setup do
    @tenant = Tenant.setup!(name: "テナントA")
    @admin = create_member(@tenant, email: "admin@example.com", display_name: "管理者さん", role: :admin)
    @sato = create_member(@tenant, email: "sato@example.com", display_name: "佐藤さん", role: :member)
    @yamada = create_member(@tenant, email: "yamada@example.com", display_name: "山田さん", role: :member)
    in_tenant do
      TenantSetting.find_by!(tenant: @tenant).update!(projects_enabled: true)
      @product = create_project("新製品開発", labels: %w[社外], members: { @sato => :leader, @yamada => :member })
      @kaizen = create_project("社内改善", members: { @sato => :member })
      @legacy = create_project("旧基盤", members: { @sato => :member })
      @legacy.suspend!(by: @admin)
    end
  end

  teardown do
    TenantContext.clear
  end

  def in_tenant(&) = TenantContext.switch(tenant: @tenant, &)

  def create_project(name, members:, labels: [])
    Project.build(tenant: @tenant).tap do |project|
      project.save_with(name:, label_names: labels)
      members.each { |user, role| GroupMember.create!(tenant: @tenant, group: project.group, tenant_user: user, role:) }
    end
  end

  def switcher_entries
    css_select("#project-switcher li a").map(&:text)
  end

  test "メニューの「プロジェクト」から、参加している有効なプロジェクトを名前だけ並べて選ばせる" do
    login(@sato)
    get top_page_path
    assert_select "dialog[data-drawer] nav a[href=?]", resume_projects_path, text: "プロジェクト"

    get resume_projects_path
    assert_redirected_to projects_path, "まだどれも開いていなければ選ばせる"
    follow_redirect!
    assert_select "h1", text: "プロジェクトを選択してください"
    assert_equal ["社内改善", "新製品開発"], css_select("#project-list li a").map(&:text)
  end

  test "最後にプロジェクトを開いてから1日以内なら、メニューの「プロジェクト」でそのプロジェクトを開く" do
    login(@sato)
    get project_path(@kaizen)
    get project_path(@product)

    travel 1.day - 1.minute do
      get resume_projects_path
      assert_redirected_to project_path(@product)
    end
    travel 1.day + 1.minute do
      get resume_projects_path
      assert_redirected_to projects_path
    end

    in_tenant { GroupMember.find_by!(group: @product.group, tenant_user: @sato).destroy! }
    get resume_projects_path
    assert_redirected_to project_path(@kaizen), "抜けたプロジェクトは飛ばし、その前に開いたものにする"
  end

  test "プロジェクトを開くと、ヘッダーにプロジェクト名、本文にラベルとメンバーを出す" do
    login(@sato)
    get project_path(@product)

    assert_response :success
    assert_select "#header-context a[href=?]", project_path(@product), text: "新製品開発"
    assert_select "#project-header h1", text: "新製品開発"
    assert_select "#project-labels li", text: "社外"
    assert_equal ["佐藤さん プロジェクト管理者", "山田さん"], css_select("#project-members tr").map { it.text.squish }
  end

  test "帯の切り替えメニューには、最近開いた順に、今も参加している有効なプロジェクトを出す" do
    login(@sato)
    get project_path(@kaizen)
    get project_path(@product)

    assert_equal ["新製品開発", "社内改善"], switcher_entries
    assert_select "#project-switcher a[aria-current=page]", text: "新製品開発"
    assert_select "#all-projects[href=?]", projects_path

    in_tenant { GroupMember.find_by!(group: @kaizen.group, tenant_user: @sato).destroy! }
    get project_path(@product)
    assert_equal ["新製品開発"], switcher_entries, "抜けたプロジェクトは出さない"
  end

  test "参加していないプロジェクトと、利用停止中のプロジェクトは開けない。テナントの管理者も同じ" do
    login(@yamada)
    get project_path(@kaizen)
    assert_response :not_found

    login(@sato)
    get project_path(@legacy)
    assert_response :not_found

    login(@admin)
    get project_path(@product)
    assert_response :not_found
    get projects_path
    assert_select "#project-list", 0
  end

  test "internal のプロジェクトは、参加していない人も開け、選ぶ画面では参加しているものと分けて並べる" do
    in_tenant { @kaizen.update_settings(visibility: "internal", drive_enabled: true) }
    login(@yamada)

    get projects_path
    assert_equal ["新製品開発"], css_select("#project-list li a").map(&:text)
    assert_equal ["社内改善"], css_select("#internal-project-list li a").map(&:text)

    get project_path(@kaizen)
    assert_response :success
    assert_equal ["社内改善"], switcher_entries
    assert_select "#rail-settings", 0, "参加していない一般の利用者は設定を変えられない"

    login(@sato)
    get projects_path
    assert_equal ["社内改善", "新製品開発"], css_select("#project-list li a").map(&:text), "参加しているものは参加している側に出す"
    assert_select "#internal-project-list", 0
  end

  test "帯の「設定」は、プロジェクト管理者とテナントの管理者だけが開ける" do
    in_tenant { @kaizen.update_settings(visibility: "internal", drive_enabled: true) }

    login(@sato)
    get project_path(@product)
    assert_select "#rail-settings[href=?]", project_settings_path(@product)
    get project_settings_path(@product)
    assert_response :success
    assert_select "#rail-settings[aria-current=page]"

    get project_settings_path(@kaizen)
    assert_response :not_found, "メンバーでもプロジェクト管理者でなければ開けない"

    login(@admin)
    get project_settings_path(@kaizen)
    assert_response :success, "テナントの管理者は、開けるプロジェクトなら設定も開ける"
    get project_settings_path(@product)
    assert_response :not_found, "参加していない private のものは、管理者でも中の画面は開けない（プロジェクト管理を使う）"
  end

  test "設定で、公開範囲とプロジェクトドライブを使うかを変える" do
    login(@sato)
    patch project_settings_path(@product), params: { project: { visibility: "internal", drive_enabled: "0" } }
    assert_redirected_to project_settings_path(@product)

    in_tenant do
      @product.reload
      assert @product.visibility_internal?
      assert_not @product.drive_enabled?
    end

    patch project_settings_path(@product), params: { project: { visibility: "public", drive_enabled: "1" } }
    assert_response :unprocessable_entity
  end

  test "ファイル管理を利用しないときは、プロジェクトドライブを使うかの欄を出さず、保存しても値を変えない" do
    in_tenant do
      Files::Setting.find_by!(tenant: @tenant).update!(enabled: false)
      @product.update_settings(visibility: "private", drive_enabled: false)
    end
    login(@sato)

    get project_settings_path(@product)
    assert_select "#project-drive", count: 0
    patch project_settings_path(@product), params: { project: { visibility: "internal" } }
    assert_redirected_to project_settings_path(@product)
    in_tenant do
      @product.reload
      assert @product.visibility_internal?
      assert_not @product.drive_enabled?
    end

    login(@admin)
    get management_project_path(@product)
    assert_select "#project-settings dt", text: "プロジェクトドライブ", count: 0
  end

  test "プロジェクト機能を利用しないにすると、メニューから消え、画面も開けない" do
    in_tenant { TenantSetting.find_by!(tenant: @tenant).update!(projects_enabled: false) }
    login(@sato)

    get top_page_path
    assert_select "dialog[data-drawer] nav", text: /プロジェクト/, count: 0
    get projects_path
    assert_response :not_found
    get resume_projects_path
    assert_response :not_found
    get project_path(@product)
    assert_response :not_found
  end
end
