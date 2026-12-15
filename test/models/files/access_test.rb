require "test_helper"

class Files::AccessTest < ActiveSupport::TestCase
  setup do
    @tenant = Tenant.setup!(name: "テナントA")
    TenantContext.apply(tenant: @tenant)

    @sales1_member = member("営業1課の人")
    @general_member = member("総務の人")
    @outsider = member("どこにも属さない人")
    @admin = member("テナント管理者", role: :admin)

    @everyone = Group.everyone_of(@tenant)
    @sales = Group.create!(tenant: @tenant, name: "営業部")
    @sales1 = Group.create!(tenant: @tenant, parent: @sales, name: "営業1課")
    @general = Group.create!(tenant: @tenant, name: "総務部")
    GroupMember.create!(tenant: @tenant, group: @sales1, tenant_user: @sales1_member)
    GroupMember.create!(tenant: @tenant, group: @general, tenant_user: @general_member)

    @drive = Files::Drive.create!(tenant: @tenant, kind: :shared)
    @root = folder("root", nil)
    @sales_folder = folder("営業", @root)
    @estimates = folder("見積", @sales_folder)
    @estimate = file("見積書.xlsx", @estimates)
    grant(@root, @everyone, :viewer)
    grant(@sales_folder, @sales, :editor)
  end

  teardown do
    TenantContext.clear
  end

  describe "#effective_permission" do
    test "ルートの「全員=閲覧者」が配下すべてに継承される" do
      assert_equal "viewer", access(@outsider).effective_permission(@estimate).role
    end

    test "上位グループへの付与は下位グループのメンバーに届く" do
      assert_equal "editor", access(@sales1_member).effective_permission(@estimates).role
    end

    test "未設定は主体ごとに判定する" do
      grant(@estimates, @general, :viewer)

      assert_equal "editor", access(@sales1_member).effective_permission(@estimates).role
      assert_equal "viewer", access(@general_member).effective_permission(@estimates).role
    end

    test "同じ主体への設定は最も近いものが効き、子で下げられる" do
      grant(@estimates, @sales, :viewer)

      assert_equal "editor", access(@sales1_member).effective_permission(@sales_folder).role
      assert_equal "viewer", access(@sales1_member).effective_permission(@estimates).role
      assert_equal "viewer", access(@sales1_member).effective_permission(@estimate).role
    end

    test "打ち消しはその主体の継承だけを無効にし、子孫にも効く" do
      grant(@estimates, @sales, :none)

      assert_equal "viewer", access(@sales1_member).effective_permission(@estimate).role, "全員からの閲覧者は残る"

      grant(@estimates, @everyone, :none)
      assert_nil access(@sales1_member).effective_permission(@estimates).role
      assert_nil access(@sales1_member).effective_permission(@estimate).role
    end

    test "打ち消した主体に孫で付与し直せる" do
      grant(@sales_folder, @everyone, :none)
      grant(@estimates, @everyone, :viewer)

      assert_nil access(@outsider).effective_permission(@sales_folder).role
      assert_equal "viewer", access(@outsider).effective_permission(@estimate).role
    end

    test "下位グループの打ち消しでは上位グループへの付与を除外できない" do
      grant(@estimates, @sales1, :none)

      assert_equal "editor", access(@sales1_member).effective_permission(@estimates).role
    end

    test "利用停止中のグループへの付与は届かず、そのメンバーは上位グループのメンバーとしても数えない" do
      grant(@estimates, @sales1, :manager)
      @sales1.suspend!(by: @admin)

      assert_equal "viewer", access(@sales1_member).effective_permission(@estimates).role, "全員からの閲覧者だけが残る"

      @sales1.reload.reactivate
      assert_equal "manager", access(@sales1_member).effective_permission(@estimates).role
    end

    test "利用停止中のグループの打ち消しが効かなくなっても、他の主体の権限は増えない" do
      grant(@estimates, @sales1, :viewer)
      grant(@estimates, @everyone, :none)
      grant(@estimate, @sales1, :none)
      @sales1.suspend!(by: @admin)

      assert_not access(@sales1_member).effective_permission(@estimate).readable?
    end

    test "本人への付与とグループへの付与は強い方を採る" do
      grant(@estimates, @sales1_member, :manager)
      grant(@sales_folder, @outsider, :none)

      assert_equal "manager", access(@sales1_member).effective_permission(@estimate).role
      assert_equal "viewer", access(@outsider).effective_permission(@estimate).role, "本人の打ち消しでは全員は消えない"
    end

    test "移動すると移動先の権限を継承する" do
      general_folder = folder("総務", @root)
      grant(general_folder, @general, :editor)

      @estimates.update!(parent: general_folder)

      assert_equal "viewer", access(@sales1_member).effective_permission(@estimate).role
      assert_equal "editor", access(@general_member).effective_permission(@estimate).role
    end

    test "特権モードのテナント管理者はすべてのノードで管理者になる" do
      grant(@sales_folder, @everyone, :none)

      assert_equal "manager", access(@admin, privileged: true).effective_permission(@estimate).role
    end

    test "特権モードでなければテナント管理者も付与された権限で判定する" do
      grant(@sales_folder, @everyone, :none)

      assert_nil access(@admin).effective_permission(@estimate).role
    end

    test "テナント管理者でなければ特権モードを指定しても効かない" do
      grant(@sales_folder, @everyone, :none)

      assert_nil access(@outsider, privileged: true).effective_permission(@estimate).role
    end
  end

  describe "#effective_permissions" do
    test "ノードごとの権限をまとめて求める" do
      hr = folder("人事", @root)
      grant(hr, @everyone, :none)
      grant(@estimates, @sales1_member, :manager)

      permissions = access(@sales1_member).effective_permissions([@sales_folder, @estimates, hr])

      assert_equal "editor", permissions[@sales_folder].role
      assert_equal "manager", permissions[@estimates].role
      assert_not permissions[hr].readable?
    end

    test "渡していないノードは権限なしとして扱う" do
      permissions = access(@outsider).effective_permissions([@sales_folder])

      assert_not permissions[@estimate].readable?
    end
  end

  describe "#readable" do
    test "閲覧できるノードだけに絞る" do
      hr = folder("人事", @root)
      review = file("評価.xlsx", hr)
      grant(hr, @everyone, :none)

      readable = access(@outsider).readable(Files::Node.all)

      assert_includes readable, @estimate
      assert_not_includes readable, hr
      assert_not_includes readable, review
    end

    test "特権モードのテナント管理者は絞り込まれない" do
      grant(@sales_folder, @everyone, :none)

      assert_equal Files::Node.count, access(@admin, privileged: true).readable(Files::Node.all).count
    end
  end

  describe "#shared_items" do
    test "親が見えず自分が見えるノードが対象になる" do
      hr = folder("人事", @root)
      review = file("評価.xlsx", hr)
      grant(hr, @everyone, :none)
      grant(review, @outsider, :viewer)
      grant(@estimate, @outsider, :editor)

      assert_equal [review], access(@outsider).shared_items
    end

    test "特権モードでも付与された権限だけで判定する" do
      hr = folder("人事", @root)
      review = file("評価.xlsx", hr)
      grant(hr, @everyone, :none)
      grant(review, @admin, :viewer)

      assert_equal [review], access(@admin, privileged: true).shared_items
    end

    test "グループドライブのルートは、所属していないグループのものだけが対象になる" do
      root = Files::Drive.group_root(@sales)
      grant(root, @everyone, :editor)

      assert_equal [root], access(@outsider).shared_items
      assert access(@outsider).outside_group_drive?(root.drive)
      assert_empty access(@sales1_member).shared_items, "下位グループのメンバーは上位にも属するので、左ペインに出る"
      assert_not access(@sales1_member).outside_group_drive?(root.drive)
    end

    test "特権モードでは、所属していないグループのドライブも左ペインに出る" do
      drive = Files::Drive.group_root(@sales).drive

      assert access(@admin).outside_group_drive?(drive)
      assert_not access(@admin, privileged: true).outside_group_drive?(drive)
      assert_not access(@outsider).outside_group_drive?(@drive)
    end
  end

  describe "#trash" do
    test "削除されたノードの親の編集者にだけ出る" do
      @estimate.update!(deleted_at: Time.current, deleted_root_id: @estimate.id)

      assert_equal [@estimate], access(@sales1_member).trash
      assert_empty access(@outsider).trash
      assert_empty access(@admin).trash
      assert_equal [@estimate], access(@admin, privileged: true).trash
    end
  end

  private

  def member(name, role: :member)
    user = User.create!(email: "#{SecureRandom.hex(4)}@example.com", password: "password1234")
    TenantUser.create!(tenant: @tenant, user: user, display_name: name, role: role, status: :active)
  end

  def folder(name, parent)
    Files::Node.create!(tenant: @tenant, drive: @drive, parent: parent, kind: :folder, name: name)
  end

  def file(name, parent)
    Files::Node.create!(tenant: @tenant, drive: @drive, parent: parent, kind: :file, name: name)
  end

  def grant(node, subject, role)
    subject_key = subject.is_a?(Group) ? :group : :tenant_user
    Files::Permission.create!(tenant: @tenant, node: node, subject_key => subject, role: role)
  end

  def access(tenant_user, privileged: false)
    Files::Access.new(tenant_user, privileged: privileged)
  end
end
