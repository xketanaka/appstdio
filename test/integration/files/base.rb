require "test_helper"

# ファイル管理の結合テストの共通の準備。組織共有ドライブに 営業 > 見積、人事（「全員」を打ち消し）と、
# ファイル 人事/評価.xlsx・議事録.docx を置く。
# 画面の表示は Vue（app/javascript/files）が受け持つので、ここでは入れ物のページと API の応答を確かめる。
# 表示のしかたは Vitest、通しの動きは E2E（test/e2e/files.spec.ts）で確かめる
class FilesIntegrationTest < ActionDispatch::IntegrationTest
  setup do
    @tenant = Tenant.setup!(name: "テナントA")
    @owner = create_member(@tenant, email: "owner@example.com", display_name: "管理者さん", role: :owner)
    @member = create_member(@tenant, email: "member@example.com", display_name: "一般さん", role: :member)
    @owner_user = @owner.user
    @member_user = @member.user

    TenantContext.switch(tenant: @tenant) do
      @root = Files::Drive.shared_root(@tenant)
      @everyone = Group.everyone_of(@tenant)
      @sales = node(:folder, "営業", @root)
      @estimates = node(:folder, "見積", @sales)
      @hr = node(:folder, "人事", @root)
      @review = file("評価.xlsx", @hr)
      @minutes = file("議事録.docx", @root, byte_size: 25_088)
      grant(@hr, @everyone, :none)
    end
  end

  teardown do
    TenantContext.clear
  end

  private

  def json
    response.parsed_body
  end

  def node(kind, name, parent)
    Files::Node.create!(tenant: @tenant, drive: parent.drive, parent: parent, kind: kind, name: name, creator: @owner)
  end

  # 画面から上げたものと同じく、版1と中身ごと作る
  def file(name, parent, byte_size: 0)
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("a" * byte_size), filename: name)
    Files::Node.create_file!(parent:, blob:, creator: @owner)
  end

  # ダイレクトアップロードの1段目で作られる blob と同じく、上げた人を付帯情報に持たせる
  def uploaded_blob(content, filename, by:)
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new(content), filename:, metadata: { uploaded_by: by.id })
  end

  def grant(node, subject, role)
    subject_key = subject.is_a?(Group) ? :group : :tenant_user
    Files::Permission.create!(tenant: @tenant, node: node, subject_key => subject, role: role)
  end
end
