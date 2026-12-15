# 課題の優先度。テナント全体で共通（doc/issues.md の付録）。既定の1つを課題を作ったときに選んでおく
class IssuePriority < ApplicationRecord
  include Positioned

  # テナントを作るときに入れるもの。名前は locale の issue_priorities.defaults
  DEFAULTS = %w[high normal low].freeze
  DEFAULT_KEY = "normal".freeze

  belongs_to :tenant

  validates :name, presence: true, length: { maximum: 50 }, uniqueness: { scope: :tenant_id }

  def self.setup!(tenant)
    DEFAULTS.each.with_index(1) do |key, position|
      create!(tenant:, name: I18n.t("issue_priorities.defaults.#{key}"), position:, selected_by_default: key == DEFAULT_KEY)
    end
  end

  # 既定にする。既定はテナントで1つ（部分一意インデックス）なので、先に今の既定を外す
  def make_default!
    transaction do
      IssuePriority.where(tenant_id:, selected_by_default: true).where.not(id:).update_all(selected_by_default: false)
      update!(selected_by_default: true)
    end
  end

  private

  def siblings
    IssuePriority.where(tenant_id:)
  end
end
