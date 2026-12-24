require "test_helper"

class TenantSettingsTest < ActionDispatch::IntegrationTest
  setup do
    @tenant = Tenant.setup!(name: "テナントA")
    @owner = create_member(@tenant, email: "owner@example.com", display_name: "オーナーさん", role: :owner)
    login(@owner)
  end

  teardown do
    TenantContext.clear
  end

  test "未設定の項目は既定の表示であることを示し、編集ボタンを置く" do
    get management_tenant_setting_path
    assert_response :success

    assert_select "#tenant-appearance", text: /未設定（AppStdio を表示）/
    assert_select "#tenant-appearance", text: /未設定（既定の色）/
    assert_select "#tenant-features", text: /利用する/
    assert_select "#edit-tenant-setting[href=?]", edit_management_tenant_setting_path
  end

  test "タイトルラベル・タイトルカラー・ロゴを保存する" do
    patch management_tenant_setting_path, params: {
      tenant_setting: { title_label: "サンプル株式会社", title_color: "#1E40AF", logo: logo_file },
      files_enabled: "1",
    }
    assert_redirected_to management_tenant_setting_path

    follow_redirect!
    assert_select "[role=status]", text: /保存しました/
    assert_select "#tenant-appearance", text: /サンプル株式会社/
    assert_select "#tenant-appearance", text: /#1e40af/
    assert_select "#tenant-appearance img"
    assert_select "#site-title", text: "サンプル株式会社"
  end

  test "既定の色を使うにすると、送られた色を捨てて未設定に戻す" do
    update_setting(title_color: "#1e40af")

    patch management_tenant_setting_path, params: {
      tenant_setting: { title_color: "#1e40af" }, use_default_color: "1", files_enabled: "1",
    }

    assert_nil setting.title_color
  end

  test "ロゴを削除する" do
    update_setting(logo: { io: StringIO.new("png"), filename: "logo.png", content_type: "image/png" })

    patch management_tenant_setting_path, params: { tenant_setting: { title_label: "" }, remove_logo: "1", files_enabled: "1" }

    assert_not_predicate setting.logo, :attached?
  end

  test "ロゴの形式が不正なら保存せず、ファイル管理の設定も変えない" do
    patch management_tenant_setting_path, params: {
      tenant_setting: { title_label: "サンプル株式会社",
                        logo: Rack::Test::UploadedFile.new(StringIO.new("<svg/>"), "image/svg+xml", original_filename: "logo.svg") },
    }

    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /PNG・JPEG・GIF・WebP/
    assert_nil setting.title_label
    assert_predicate files_setting, :enabled?
    # 保存していない値はヘッダーに出さない
    assert_select "#site-title", text: /\AA\s*AppStdio\z/
  end

  test "ファイル管理を利用しないにする" do
    patch management_tenant_setting_path, params: { tenant_setting: { title_label: "" } }

    assert_not_predicate files_setting, :enabled?
    follow_redirect!
    assert_select "#tenant-features", text: /利用しない/
  end

  test "古い版の保持日数を保存し、空にすると無制限に戻す" do
    get management_tenant_setting_path
    assert_select "#tenant-features", text: /無制限/

    patch management_tenant_setting_path, params: { tenant_setting: { title_label: "" }, files_enabled: "1", version_retention_days: "30" }
    assert_equal 30, files_setting.version_retention_days
    follow_redirect!
    assert_select "#tenant-features", text: /最新でなくなってから 30 日/

    patch management_tenant_setting_path, params: { tenant_setting: { title_label: "" }, files_enabled: "1", version_retention_days: "" }
    assert_nil files_setting.version_retention_days
  end

  test "保持日数が1以上の整数でなければ保存しない" do
    patch management_tenant_setting_path, params: { tenant_setting: { title_label: "" }, files_enabled: "1", version_retention_days: "0" }

    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /古い版の保持日数/
    assert_nil files_setting.version_retention_days
  end

  test "招待の有効期限は既定で3日、1〜30日の間で変えられる" do
    get management_tenant_setting_path
    assert_select "#tenant-users", text: /招待メールを送ってから 3 日/

    patch management_tenant_setting_path, params: { tenant_setting: { title_label: "", invitation_expiry_days: "14" } }
    assert_equal 14, setting.invitation_expiry_days

    patch management_tenant_setting_path, params: { tenant_setting: { title_label: "", invitation_expiry_days: "31" } }
    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /招待の有効期限/
    assert_equal 14, setting.invitation_expiry_days
  end

  test "プロジェクト機能は既定では使わず、利用するにするとメニューのファイルの上と、管理メニューのグループ管理と組織設定の間にプロジェクト管理と課題管理設定を出す" do
    get management_tenant_setting_path
    assert_select "#tenant-features dt", text: "プロジェクト機能" do |dt|
      assert_equal "利用しない", dt.first.next_element.text.strip
    end
    assert_select "dialog[data-drawer] nav", text: /プロジェクト/, count: 0
    assert_select "#side-pane nav", text: /プロジェクト管理/, count: 0

    get edit_management_tenant_setting_path
    checkboxes = css_select("#tenant-setting-form input[type=checkbox]").map { it["name"] }
    start = checkboxes.index("projects_enabled")
    assert_equal %w[projects_enabled issues_enabled issues_author_can_delete files_enabled], checkboxes[start, 4]

    patch management_tenant_setting_path,
      params: { tenant_setting: { title_label: "" }, projects_enabled: "1", issues_enabled: "1", files_enabled: "1" }
    assert_predicate setting, :projects_enabled?
    follow_redirect!

    assert_select "#tenant-features dt", text: "プロジェクト機能" do |dt|
      assert_equal "利用する", dt.first.next_element.text.strip
    end
    drawer = css_select("dialog[data-drawer] nav").first.text.split.first(2)
    assert_equal %w[プロジェクト ファイル], drawer
    menu = css_select("#side-pane nav").first.text.split
    assert_equal %w[利用者管理 グループ管理 プロジェクト管理 課題管理設定 組織設定], menu
    assert_select "#side-pane nav a[href=?]", management_projects_path, text: "プロジェクト管理"
    TenantContext.switch(tenant: @tenant) { assert Group.project_root.exists? }

    patch management_tenant_setting_path, params: { tenant_setting: { title_label: "" }, files_enabled: "1" }
    assert_not_predicate setting, :projects_enabled?
    # 利用しないに戻しても、「プロジェクト」グループは消さない
    TenantContext.switch(tenant: @tenant) { assert Group.project_root.exists? }
  end

  test "課題管理は既定で利用し、利用しないにすると管理メニューから課題管理設定を消して開けなくする" do
    update_setting(projects_enabled: true)
    get management_tenant_setting_path
    assert_select "#tenant-features dt", text: "課題管理" do |dt|
      assert_equal "利用する", dt.first.next_element.text.strip
    end

    patch management_tenant_setting_path, params: { tenant_setting: { title_label: "" }, projects_enabled: "1", files_enabled: "1" }
    assert_not_predicate issues_setting, :enabled?
    follow_redirect!
    assert_select "#tenant-features dt", text: "課題管理" do |dt|
      assert_equal "利用しない", dt.first.next_element.text.strip
    end
    assert_select "#side-pane nav", text: /プロジェクト管理/
    assert_select "#side-pane nav", text: /課題管理設定/, count: 0
    get management_issue_settings_path
    assert_response :not_found
  end

  test "作成者が自分の課題を削除できるかは、既定ではできるで、外せる" do
    get management_tenant_setting_path
    assert_select "#tenant-features dt", text: "課題の削除" do |dt|
      assert_match(/作成者が削除できる/, dt.first.next_element.text)
    end

    patch management_tenant_setting_path, params: { tenant_setting: { title_label: "" }, issues_enabled: "1", files_enabled: "1" }
    assert_not_predicate issues_setting, :author_can_delete?
    patch management_tenant_setting_path,
      params: { tenant_setting: { title_label: "" }, issues_enabled: "1", issues_author_can_delete: "1", files_enabled: "1" }
    assert_predicate issues_setting, :author_can_delete?
  end

  test "課題管理を利用するにしていても、プロジェクト機能を利用しないなら課題管理設定は出さない" do
    assert_predicate issues_setting, :enabled?

    get management_tenant_setting_path
    assert_select "#side-pane nav", text: /課題管理設定/, count: 0
    get management_issue_settings_path
    assert_response :not_found
  end

  test "利用しないにしたとき、有効なプロジェクトが残っていれば、止め方を案内する" do
    update_setting(projects_enabled: true)
    TenantContext.switch(tenant: @tenant) do
      Project.build(tenant: @tenant).save_with(name: "基幹システム更改", label_names: [])
      Project.build(tenant: @tenant).save_with(name: "新人研修", label_names: [])
      Project.build(tenant: @tenant).tap { it.save_with(name: "旧システム保守", label_names: []) }.suspend!(by: @owner)
    end

    patch management_tenant_setting_path, params: { tenant_setting: { title_label: "" }, files_enabled: "1" }
    follow_redirect!

    assert_select "[role=status]", text: /保存しました/
    assert_select "[role=alert]", text: /有効なプロジェクトが 2 件残っています/
    TenantContext.switch(tenant: @tenant) { assert_equal 2, Project.active.count, "プロジェクトの状態は変えない" }

    # 利用しないのまま保存し直したときは、もう案内しない
    patch management_tenant_setting_path, params: { tenant_setting: { title_label: "" }, files_enabled: "1" }
    follow_redirect!
    assert_select "[role=alert]", count: 0
  end

  test "利用しないにしたとき、有効なプロジェクトが無ければ案内しない" do
    update_setting(projects_enabled: true)

    patch management_tenant_setting_path, params: { tenant_setting: { title_label: "" }, files_enabled: "1" }
    follow_redirect!

    assert_select "[role=alert]", count: 0
  end

  test "最上位に「プロジェクト」という部署があると、プロジェクト機能を利用するにできない" do
    TenantContext.switch(tenant: @tenant) { Group.create!(tenant: @tenant, name: "プロジェクト") }

    patch management_tenant_setting_path, params: { tenant_setting: { title_label: "" }, projects_enabled: "1", files_enabled: "1" }

    assert_response :unprocessable_entity
    assert_select "[role=alert]", text: /同じ名前の最上位のグループの名前を変えてから/
    assert_not_predicate setting, :projects_enabled?
  end

  private

  # RLS があるので、読むのも書くのもテナントのコンテキストの中で行う
  def setting
    TenantContext.switch(tenant: @tenant) { TenantSetting.find_by!(tenant: @tenant) }
  end

  def files_setting
    TenantContext.switch(tenant: @tenant) { Files::Setting.find_by!(tenant: @tenant) }
  end

  def issues_setting
    TenantContext.switch(tenant: @tenant) { Issues::Setting.find_by!(tenant: @tenant) }
  end

  def update_setting(**attributes)
    TenantContext.switch(tenant: @tenant) { setting.update!(**attributes) }
  end

  def logo_file
    Rack::Test::UploadedFile.new(StringIO.new("png"), "image/png", original_filename: "logo.png")
  end
end
