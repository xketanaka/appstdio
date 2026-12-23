module Issues
  # 組織ごとの課題管理の設定。課題管理が使えるのは、プロジェクト機能も利用するときだけ（Tenant#issues_enabled?）
  class Setting < ApplicationRecord
    # 省略すると名前空間を外した :setting を逆の関連と推定し、Tenant#setting（TenantSetting）を上書きする
    belongs_to :tenant, inverse_of: :issues_setting

    validates :tenant_id, uniqueness: true
  end
end
