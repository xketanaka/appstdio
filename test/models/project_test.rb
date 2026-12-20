require "test_helper"

class ProjectTest < ActiveSupport::TestCase
  setup do
    @tenant = Tenant.setup!(name: "テナントA")
    TenantContext.apply(tenant: @tenant)
    @owner = TenantUser.create!(tenant: @tenant, user: User.create!(email: "o@example.com", password: "password1234"),
      display_name: "オーナー", role: :owner, status: :active)
  end

  teardown do
    TenantContext.clear
  end

  def create_project(name, labels: [])
    Project.build(tenant: @tenant).tap { assert it.save_with(name:, label_names: labels) }
  end

  test "作ると、最上位の「プロジェクト」の下にグループを作り、ラベルを付ける" do
    project = create_project("新製品開発", labels: %w[社外])

    assert project.group.project?
    assert project.group.parent.project_root?
    assert_equal "プロジェクト", project.group.parent.name
    assert_equal "新製品開発", project.name
    assert_equal %w[社外], project.labels.pluck(:name)
    assert_equal 1, Group.project_root.count

    create_project("社内改善")
    assert_equal 1, Group.project_root.count
  end

  test "有効なプロジェクトどうしで名前は重ならず、誤りはプロジェクト名として出す" do
    create_project("新製品開発")

    project = Project.build(tenant: @tenant)
    assert_not project.save_with(name: "新製品開発", label_names: [])
    assert_includes project.errors.full_messages, "プロジェクト名が他のプロジェクトと重複しています。"
    assert_not project.persisted?
    assert_equal 1, Group.project.count
  end

  test "ラベルの誤りで保存できなければ、グループもプロジェクトも作らない" do
    project = Project.build(tenant: @tenant)

    assert_not project.save_with(name: "新製品開発", label_names: ["あ" * 256])
    assert_not_empty project.errors[:base]
    assert_equal 0, Group.project.count
    assert_equal 0, Project.count
  end

  test "利用停止・再開はグループに対して行い、名前が重なる有効なプロジェクトがあれば再開できない" do
    project = create_project("新製品開発")

    project.suspend!(by: @owner)
    assert project.reload.suspended?
    assert_equal [project], Project.suspended.to_a
    create_project("新製品開発")

    assert_equal [:name_taken, {}], project.reactivation_blocker
    assert_not project.reactivate
  end

  test "削除するとグループも消える" do
    project = create_project("新製品開発")

    project.destroy_with_group!

    assert_equal 0, Project.count
    assert_equal 0, Group.project.count
  end

  test "internal にするとドライブのルートに「全員=編集者」を足し、private に戻すと変えていても消す" do
    project = create_project("新製品開発")
    everyone = Group.everyone_of(@tenant)
    assert_nil Files::Drive.group_drive.find_by(group: project.group), "既定（private・使う）ではドライブを作らない"

    assert project.update_settings(visibility: "internal", drive_enabled: true)
    root = Files::Drive.group_drive.find_by!(group: project.group).root
    assert_equal "editor", root.permissions.find_by!(group: everyone).role

    nested = Files::Node.create_folder!(parent: root, name: "公開", creator: @owner)
    nested.permissions.create!(tenant: @tenant, group: everyone, role: :viewer)
    root.permissions.find_by!(group: everyone).update!(role: :viewer)
    assert project.save_with(name: "新製品開発2", label_names: [])
    assert_equal "viewer", root.permissions.find_by!(group: everyone).role, "可視性が変わらなければ共有設定に触らない"

    root.permissions.where(group: everyone).delete_all
    assert project.update_settings(visibility: "internal", drive_enabled: true)
    assert_not root.permissions.exists?(group: everyone), "共有設定で外したものを足し直さない"

    assert project.update_settings(visibility: "private", drive_enabled: true)
    assert project.update_settings(visibility: "internal", drive_enabled: true)
    assert project.update_settings(visibility: "private", drive_enabled: true)
    assert_not root.permissions.exists?(group: everyone)
    assert nested.permissions.exists?(group: everyone), "下のフォルダの「全員」への共有は残す"
  end

  test "プロジェクトドライブを使わないにすると、ドライブを止め、使うようにすると戻す" do
    project = create_project("新製品開発")

    assert project.update_settings(visibility: "private", drive_enabled: false)
    assert_not project.drive_enabled?
    assert Files::Drive.unavailable.exists?(group: project.group)

    assert project.update_settings(visibility: "private", drive_enabled: true)
    assert project.drive_enabled?
  end

  test "知らない可視性では保存しない" do
    project = create_project("新製品開発")

    assert_not project.update_settings(visibility: "public", drive_enabled: true)
    assert_equal "private", project.reload.visibility
  end

  test "最上位の「プロジェクト」と同じ名前の部署が最上位にあると、作れない" do
    Group.create!(tenant: @tenant, name: "プロジェクト")

    assert_raises(ActiveRecord::RecordInvalid) { Group.project_root_of!(@tenant) }
  end

  test "プロジェクトのグループの下や、「プロジェクト」の下には部署を置けず、プロジェクトのグループは「プロジェクト」の直下にだけ置ける" do
    project = create_project("新製品開発")
    root = project.group.parent

    assert_not Group.new(tenant: @tenant, name: "チーム", parent: project.group).valid?
    assert_not Group.new(tenant: @tenant, name: "チーム", parent: root).valid?
    assert_not Group.new(tenant: @tenant, kind: :project, name: "直下でない", parent: Group.create!(tenant: @tenant, name: "営業部")).valid?
    assert_not Group.new(tenant: @tenant, kind: :project, name: "最上位").valid?
  end

  describe "ステータスの一覧" do
    test "作ると、「新しいプロジェクトで使う」ステータスをプールの順に入れ、最初のものを初期ステータスにする" do
      IssueStatus.find_by!(name: "対応済み").update!(used_by_new_projects: false)
      project = create_project("新製品開発")

      assert_equal %w[未着手 対応中 完了], project.project_statuses.map(&:name)
      assert_equal ["未着手"], project.project_statuses.select(&:initial?).map(&:name)

      project.save_with(name: "新製品開発2", label_names: [])
      assert_equal 3, project.project_statuses.count, "名前を変えただけでは足さない"
    end

    test "初期ステータスを替える。初期ステータスは外せない" do
      project = create_project("新製品開発")
      initial, doing = project.project_statuses.first(2)

      assert_not project.remove_status(initial)
      project.make_initial!(doing)
      assert_equal [doing], project.project_statuses.reload.select(&:initial?)
      assert project.remove_status(initial.reload)
      assert_equal %w[対応中 対応済み 完了], project.project_statuses.reload.map(&:name)
    end

    test "プールに新しく作ったステータスは、一覧の最後に足す。作れなければ何も足さない" do
      project = create_project("新製品開発")

      assert project.create_status(IssueStatus.new(name: "保留", category: "in_progress"))
      assert_equal "保留", project.project_statuses.reload.last.name
      assert_equal "保留", IssueStatus.ordered.last.name

      assert_not project.create_status(IssueStatus.new(name: "保留", category: "open"))
      assert_equal 5, project.project_statuses.count
    end

    test "このプロジェクトだけが使っているステータスは、一覧から外してプールからも消せる" do
      project = create_project("新製品開発")
      other = create_project("社内改善")
      hold = IssueStatus.new(name: "保留", category: "in_progress")
      project.create_status(hold)

      assert_not project.delete_status(IssueStatus.find_by!(name: "対応中")), "ほかのプロジェクトも使っている"
      assert project.delete_status(hold)
      assert_not IssueStatus.exists?(hold.id)
      assert_equal 4, other.project_statuses.count
    end
  end

  describe "優先度の一覧" do
    test "作ると、「新しいプロジェクトで使う」優先度をプールの順に入れ、プールの既定を既定にする" do
      IssuePriority.find_by!(name: "低").update!(used_by_new_projects: false)
      project = create_project("新製品開発")

      assert_equal %w[高 通常], project.project_priorities.map(&:name)
      assert_equal ["通常"], project.project_priorities.select(&:selected_by_default?).map(&:name)
    end

    test "プールの既定が「新しいプロジェクトで使う」でなければ、最初のものを既定にする" do
      IssuePriority.find_by!(name: "通常").update!(used_by_new_projects: false)
      project = create_project("新製品開発")

      assert_equal %w[高 低], project.project_priorities.map(&:name)
      assert_equal ["高"], project.project_priorities.select(&:selected_by_default?).map(&:name)
    end

    test "既定を替える。既定のものは外せない" do
      project = create_project("新製品開発")
      high, normal = project.project_priorities.first(2)

      assert_not project.remove_priority(normal)
      project.make_default_priority!(high)
      assert_equal [high], project.project_priorities.reload.select(&:selected_by_default?)
      assert project.remove_priority(normal.reload)
      assert_equal %w[高 低], project.project_priorities.reload.map(&:name)
    end

    test "このプロジェクトだけが使っている優先度は、一覧から外してプールからも消せる。既定のものは消せない" do
      project = create_project("新製品開発")
      urgent = IssuePriority.new(name: "至急")

      assert project.create_priority(urgent)
      assert_equal "至急", project.project_priorities.reload.last.name
      assert_not project.create_priority(IssuePriority.new(name: "至急")), "名前が重なる"

      assert_not project.delete_priority(IssuePriority.find_by!(name: "通常")), "このプロジェクトの既定"
      IssuePriority.find_by!(name: "至急").make_default!
      assert_not project.delete_priority(urgent.reload), "プールの既定"
      IssuePriority.find_by!(name: "通常").make_default!
      assert project.delete_priority(urgent.reload)
      assert_not IssuePriority.exists?(urgent.id)
    end

    test "プロジェクトが使っている優先度は、プールから消せない" do
      create_project("新製品開発")
      low = IssuePriority.find_by!(name: "低")

      assert_not low.destroy
      assert IssuePriority.exists?(low.id)
    end
  end
end
