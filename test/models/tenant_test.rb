require "test_helper"

class TenantTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper

  teardown do
    TenantContext.clear
  end

  describe ".setup!" do
    test "「全員」グループを作る" do
      tenant = Tenant.setup!(name: "テナントA")

      TenantContext.switch(tenant: tenant) do
        assert_equal ["全員"], Group.everyone.pluck(:name)
      end
    end

    test "組織設定とファイル管理の設定の行を作り、ファイル管理は使う状態にする" do
      tenant = Tenant.setup!(name: "テナントA")

      TenantContext.switch(tenant: tenant) do
        assert_predicate tenant.setting, :present?
        assert_predicate tenant.files_setting, :enabled?
      end
    end

    test "作成の前に設定していたコンテキストに戻す" do
      other = Tenant.setup!(name: "テナントB")
      TenantContext.apply(tenant: other)

      Tenant.setup!(name: "テナントA")

      assert_equal other.id, TenantContext.tenant_id
    end
  end

  describe ".setup_with_owner" do
    test "最初のオーナーを招待中として加え、招待メールを送る" do
      tenant = nil
      assert_enqueued_emails 1 do
        tenant = Tenant.setup_with_owner(name: "テナントA", owner_email: "owner@example.com", owner_display_name: "Aさん")
      end

      assert_predicate tenant, :persisted?
      TenantContext.switch(tenant:) do
        owner = TenantUser.sole
        assert_predicate owner, :owner?
        assert_predicate owner, :invited?
        assert_not_nil owner.invitation_sent_at
      end
    end

    test "オーナーを加えられなければ、テナントも作らず、誤りをオーナーの欄に持たせる" do
      tenant = nil
      assert_no_difference ["Tenant.count", "User.count"] do
        assert_no_enqueued_emails do
          tenant = Tenant.setup_with_owner(name: "テナントA", owner_email: "not-an-email", owner_display_name: "Aさん")
        end
      end

      assert_predicate tenant, :new_record?
      assert_predicate tenant.errors[:owner_email], :any?
    end

    test "入力が空なら、まとめて誤りにする" do
      tenant = Tenant.setup_with_owner(name: "", owner_email: "", owner_display_name: "")

      assert_equal %i[name owner_email owner_display_name].sort, tenant.errors.attribute_names.sort
    end
  end
end
