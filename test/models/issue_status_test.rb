require "test_helper"

class IssueStatusTest < ActiveSupport::TestCase
  setup do
    @tenant = Tenant.setup!(name: "テナントA")
    TenantContext.apply(tenant: @tenant)
  end

  teardown do
    TenantContext.clear
  end

  def create_project(name)
    Project.build(tenant: @tenant).tap { assert it.save_with(name:, label_names: []) }
  end

  test "テナントを作ると、既定のステータスと優先度が入る" do
    assert_equal [%w[未着手 open], %w[処理中 in_progress], %w[処理済み in_progress], %w[完了 closed]],
      IssueStatus.ordered.map { [it.name, it.category] }
    assert IssueStatus.all.all?(&:used_by_new_projects?)
    assert_equal %w[高 通常 低], IssuePriority.ordered.pluck(:name)
    assert_equal "通常", IssuePriority.find_by!(selected_by_default: true).name
  end

  test "名前はテナントの中で重ならず、カテゴリは決まったものだけ" do
    status = IssueStatus.new(tenant: @tenant, name: "未着手", category: "open").place_last
    assert_not status.valid?
    assert status.errors.added?(:name, :taken, value: "未着手")

    assert_not IssueStatus.new(tenant: @tenant, name: "保留", category: "pending").place_last.valid?
  end

  test "隣と入れ替えて並べ替える。端では何もしない" do
    first, second = IssueStatus.ordered.first(2)

    second.move!("up")
    assert_equal %w[処理中 未着手 処理済み 完了], IssueStatus.ordered.pluck(:name)

    IssueStatus.find_by!(name: "処理中").move!("up")
    assert_equal %w[処理中 未着手 処理済み 完了], IssueStatus.ordered.pluck(:name)

    first.reload.move!("down")
    assert_equal %w[処理中 処理済み 未着手 完了], IssueStatus.ordered.pluck(:name)
  end

  test "使っているプロジェクトがそのプロジェクトだけかを判断する" do
    product = create_project("新製品開発")
    kaizen = create_project("社内改善")
    hold = IssueStatus.new(tenant: @tenant, name: "保留", category: "in_progress")
    assert product.create_status(hold)

    assert hold.used_only_by?(product)
    assert_not hold.used_only_by?(kaizen)

    kaizen.add_status!(hold)
    assert_not hold.used_only_by?(product)
    assert_not IssueStatus.find_by!(name: "未着手").used_only_by?(product)
  end

  test "プロジェクトが使っているステータスは消せない" do
    create_project("新製品開発")
    status = IssueStatus.find_by!(name: "処理済み")

    assert_not status.destroy
    assert IssueStatus.exists?(status.id)
  end

  test "優先度の既定は1つだけで、既定にすると今の既定が外れる" do
    high = IssuePriority.find_by!(name: "高")
    high.make_default!

    assert_equal ["高"], IssuePriority.where(selected_by_default: true).pluck(:name)
  end
end
