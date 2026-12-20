require "test_helper"

class Issues::StatusTest < ActiveSupport::TestCase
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
    assert_equal [%w[未着手 open], %w[対応中 in_progress], %w[対応済み in_progress], %w[完了 closed]],
      Issues::Status.ordered.map { [it.name, it.category] }
    assert Issues::Status.all.all?(&:used_by_new_projects?)
    assert_equal %w[高 通常 低], Issues::Priority.ordered.pluck(:name)
    assert_equal "通常", Issues::Priority.find_by!(selected_by_default: true).name
  end

  test "名前はテナントの中で重ならず、カテゴリは決まったものだけ" do
    status = Issues::Status.new(tenant: @tenant, name: "未着手", category: "open").place_last
    assert_not status.valid?
    assert status.errors.added?(:name, :taken, value: "未着手")

    assert_not Issues::Status.new(tenant: @tenant, name: "保留", category: "pending").place_last.valid?
  end

  test "隣と入れ替えて並べ替える。端では何もしない" do
    first, second = Issues::Status.ordered.first(2)

    second.move!("up")
    assert_equal %w[対応中 未着手 対応済み 完了], Issues::Status.ordered.pluck(:name)

    Issues::Status.find_by!(name: "対応中").move!("up")
    assert_equal %w[対応中 未着手 対応済み 完了], Issues::Status.ordered.pluck(:name)

    first.reload.move!("down")
    assert_equal %w[対応中 対応済み 未着手 完了], Issues::Status.ordered.pluck(:name)
  end

  test "使っているプロジェクトがそのプロジェクトだけかを判断する" do
    product = create_project("新製品開発")
    kaizen = create_project("社内改善")
    hold = Issues::Status.new(tenant: @tenant, name: "保留", category: "in_progress")
    assert product.create_issue_status(hold)

    assert hold.used_only_by?(product)
    assert_not hold.used_only_by?(kaizen)

    kaizen.add_issue_status!(hold)
    assert_not hold.used_only_by?(product)
    assert_not Issues::Status.find_by!(name: "未着手").used_only_by?(product)
  end

  test "プロジェクトが使っているステータスは消せない" do
    create_project("新製品開発")
    status = Issues::Status.find_by!(name: "対応済み")

    assert_not status.destroy
    assert Issues::Status.exists?(status.id)
  end

  test "優先度の既定は1つだけで、既定にすると今の既定が外れる" do
    high = Issues::Priority.find_by!(name: "高")
    high.make_default!

    assert_equal ["高"], Issues::Priority.where(selected_by_default: true).pluck(:name)
  end
end
