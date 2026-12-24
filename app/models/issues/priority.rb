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

    # 消すときの代わりにできるもの。使っているすべてのプロジェクトの一覧にあるもの
    def replacement_candidates
      using = ProjectPriority.where(priority: self)
      Priority.where.not(id:).where(
        id: ProjectPriority.where(project_id: using.select(:project_id)).group(:priority_id)
          .having("count(*) = ?", using.count).select(:priority_id),
      )
    end

    # 使っているプロジェクトごとの課題の件数。{ project_id => [未完了, クローズ] }
    def issue_counts_by_project
      unclosed = issues.unclosed.group(:project_id).count
      issues.group(:project_id).count.to_h { |project_id, count| [project_id, [unclosed[project_id].to_i, count - unclosed[project_id].to_i]] }
    end

    # プールから消す。使っているプロジェクトでは一覧から外して既定の印を to へ移し、課題（クローズしたものも）を to へ移す。
    # to は replacement_candidates のどれか。どのプロジェクトも使っていなければ要らない。消せなければ false
    def destroy_replacing_with(to)
      using = ProjectPriority.where(priority: self)
      return false if using.exists? && !replacement_candidates.exists?(to&.id)

      transaction do
        # 関連（project_priorities）で読むと、destroy! の restrict が読んだ時の行を見て消せなくなる
        using.find_each do |project_priority|
          project_priority.destroy!
          if project_priority.selected_by_default?
            ProjectPriority.find_by!(project_id: project_priority.project_id, priority: to).update!(selected_by_default: true)
          end
        end
        # 課題の中身を直したのではないので、更新日時は変えない
        issues.update_all(priority_id: to.id) if to
        destroy!
      end
      true
    end

    private

    def siblings
      Priority.where(tenant_id:)
    end
  end
end
