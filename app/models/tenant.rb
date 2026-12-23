class Tenant < ApplicationRecord
  has_many :tenant_users, dependent: :destroy
  has_many :users, through: :tenant_users
  has_one :setting, class_name: "TenantSetting", dependent: :destroy
  has_one :files_setting, class_name: "Files::Setting", dependent: :destroy
  has_one :issues_setting, class_name: "Issues::Setting", dependent: :destroy
  belongs_to :suspended_by, class_name: "Operator", optional: true

  enum :status, { active: "active", suspended: "suspended" }, validate: true

  # 運営者画面の追加の画面の入力を持つだけで、保存しない（最初のオーナーは tenant_users と users に入る）
  attribute :owner_email, :string
  attribute :owner_display_name, :string

  validates :name, presence: true, length: { maximum: 255 }
  validates :owner_email, :owner_display_name, presence: true, on: :setup_with_owner

  # テナントは必ずこれで作る。create! だと「全員」グループや設定の行などの初期データが無い
  def self.setup!(**attributes)
    transaction do
      tenant = create!(**attributes)
      # groups は RLS が掛かっているので、作るテナントのコンテキストで入れる
      TenantContext.switch(tenant: tenant) do
        Group.create!(tenant: tenant, kind: :everyone, name: I18n.t("groups.everyone"))
        TenantSetting.create!(tenant: tenant)
        Files::Setting.create!(tenant: tenant, enabled: true)
        Issues::Setting.create!(tenant: tenant, enabled: true)
        Issues::Status.setup!(tenant)
        Issues::Priority.setup!(tenant)
      end
      tenant
    end
  end

  # 運営者画面でテナントを作り、最初のオーナーを招待中として加えて招待メールを送る。作ったばかりのテナントには
  # 誰もいないので、オーナーを加えられなければテナントも作らず、誤りを持たせた未保存のテナントを返す
  def self.setup_with_owner(name:, owner_email:, owner_display_name:)
    tenant = new(name:, owner_email:, owner_display_name:)
    return tenant unless tenant.valid?(:setup_with_owner)

    owner = transaction do
      created = setup!(name:)
      invited = TenantContext.switch(tenant: created) do
        TenantUser.invite(tenant: created, email: owner_email, display_name: owner_display_name, role: :owner)
      end
      invited.errors.each do |error|
        tenant.errors.add({ email: :owner_email, display_name: :owner_display_name }.fetch(error.attribute, :base), error.message)
      end
      raise ActiveRecord::Rollback if tenant.errors.any?

      invited
    end
    return tenant unless owner

    TenantContext.switch(tenant: owner.tenant) { owner.send_invitation!(by: nil) }
    owner.tenant
  end

  # 課題管理を使えるか。課題はプロジェクトの中にしか無いので、プロジェクト機能も利用するときだけ
  def issues_enabled?
    setting.projects_enabled? && issues_setting.enabled?
  end

  # 運営者画面からだけ呼ぶ。tenants には RLS が無いので、利用者側から書き換えないこと
  def suspend!(by:)
    update!(status: :suspended, suspended_at: Time.current, suspended_by: by)
  end

  def resume!
    update!(status: :active, suspended_at: nil, suspended_by: nil)
  end
end
