module Issues
  # 課題（doc/issues.md）。番号はプロジェクトごとの通し番号で、URL にも使う（to_param）
  class Issue < ApplicationRecord
    belongs_to :tenant
    belongs_to :project
    belongs_to :status, class_name: "Issues::Status"
    belongs_to :priority, class_name: "Issues::Priority"
    belongs_to :assignee, class_name: "TenantUser", optional: true
    belongs_to :author, class_name: "TenantUser"

    normalizes :title, with: ->(title) { title.strip }

    validates :title, presence: true, length: { maximum: 255 }
    validates :description, length: { maximum: 100_000 }
    validate :status_must_be_used_by_project, :priority_must_be_used_by_project, :assignee_must_be_candidate

    scope :unclosed, -> { where.not(status_id: Status.category_closed.select(:id)) }

    # 新しい課題。ステータスはプロジェクトの初期ステータス、優先度はプロジェクトの既定
    def self.build_in(project, author:)
      new(tenant: project.tenant, project:, author:,
        status: project.project_issue_statuses.find_by(initial: true)&.status,
        priority: project.project_issue_priorities.find_by(selected_by_default: true)&.priority)
    end

    def to_param
      number.to_s
    end

    # 番号を振って作る。保存できなければ false。「今の最大＋1」だと同時に作ったときに重なるので、
    # プロジェクトの行をロックして、そこに持つ次の番号を進める
    def create_numbered
      return false unless valid?

      transaction do
        project.lock!
        self.number = project.next_issue_number
        save!
        project.update_columns(next_issue_number: number + 1)
      end
      true
    end

    # 消せるか。プロジェクトの設定を変えられる人と、組織で許していれば作った人
    def deletable_by?(tenant_user)
      project.manageable_by?(tenant_user) || (author_id == tenant_user.id && tenant.issues_setting.author_can_delete?)
    end

    private

    # 一覧から外されたものを持つ課題も、ほかの項目を直して保存できるよう、変えたときだけ確かめる
    def status_must_be_used_by_project
      return unless status_id_changed? && status_id

      errors.add(:status, :inclusion) unless project.project_issue_statuses.exists?(status_id:)
    end

    def priority_must_be_used_by_project
      return unless priority_id_changed? && priority_id

      errors.add(:priority, :inclusion) unless project.project_issue_priorities.exists?(priority_id:)
    end

    def assignee_must_be_candidate
      return unless assignee_id_changed? && assignee_id

      errors.add(:assignee, :inclusion) unless project.assignee_candidates.any? { it.id == assignee_id }
    end
  end
end
