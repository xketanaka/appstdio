module Issues
  # 課題の優先度のプール（doc/issues.md の「優先度」）。テナントで1つ持ち、
  # プロジェクトはここから選んで使う（Issues::ProjectPriority）。既定の1つは、新しいプロジェクトでの既定
  class Priority < ApplicationRecord
    include Positioned

    # テナントを作るときに入れるもの。名前は locale の issue_priorities.defaults
    DEFAULTS = %w[high normal low].freeze
    DEFAULT_KEY = "normal".freeze

    belongs_to :tenant
    has_many :project_priorities, class_name: "Issues::ProjectPriority", dependent: :restrict_with_error
    has_many :issues, class_name: "Issues::Issue", dependent: :restrict_with_error

    validates :name, presence: true, length: { maximum: 50 }, uniqueness: { scope: :tenant_id }

    def self.setup!(tenant)
      DEFAULTS.each.with_index(1) do |key, position|
        create!(tenant:, name: I18n.t("issue_priorities.defaults.#{key}"), position:, used_by_new_projects: true,
          selected_by_default: key == DEFAULT_KEY)
      end
    end

    # 既定にする。既定はテナントで1つ（部分一意インデックス）なので、先に今の既定を外す
    def make_default!
      transaction do
        Priority.where(tenant_id:, selected_by_default: true).where.not(id:).update_all(selected_by_default: false)
        update!(selected_by_default: true)
      end
    end

    private

    def siblings
      Priority.where(tenant_id:)
    end
  end
end
