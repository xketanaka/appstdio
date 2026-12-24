module Issues
  # 課題のステータスのプール（doc/issues.md の「ステータスのプール」）。テナントで1つ持ち、
  # プロジェクトはここから選んで使う（Issues::ProjectStatus）
  class Status < ApplicationRecord
    include Positioned

    # テナントを作るときに入れるもの。名前は locale の issue_statuses.defaults
    DEFAULTS = { not_started: "open", in_progress: "in_progress", resolved: "in_progress", closed: "closed" }.freeze

    belongs_to :tenant
    has_many :project_statuses, class_name: "Issues::ProjectStatus", dependent: :restrict_with_error
    has_many :issues, class_name: "Issues::Issue", dependent: :restrict_with_error

    # カテゴリは全プロジェクト共通で固定。接頭辞が無いと、スコープ open が Kernel#open とぶつかる
    enum :category, { open: "open", in_progress: "in_progress", closed: "closed" }, prefix: true, validate: true

    validates :name, presence: true, length: { maximum: 50 }, uniqueness: { scope: :tenant_id }
    validates :description, length: { maximum: 200 }

    def self.setup!(tenant)
      DEFAULTS.each.with_index(1) do |(key, category), position|
        create!(tenant:, name: I18n.t("issue_statuses.defaults.#{key}"), category:, position:, used_by_new_projects: true)
      end
    end

    # このプロジェクトだけが使っているか。プロジェクトの管理者が編集・削除できるのはこのときだけ
    def used_only_by?(project)
      project_statuses.distinct.pluck(:project_id) == [project.id]
    end

    # 消すときの代わりにできるもの。使っているすべてのプロジェクトの一覧にあるもの
    def replacement_candidates
      using = ProjectStatus.where(status: self)
      Status.where.not(id:).where(
        id: ProjectStatus.where(project_id: using.select(:project_id)).group(:status_id)
          .having("count(*) = ?", using.count).select(:status_id),
      )
    end

    # 使っているプロジェクトごとの課題の件数。{ project_id => [未完了, クローズ] }
    def issue_counts_by_project
      unclosed = issues.unclosed.group(:project_id).count
      issues.group(:project_id).count.to_h { |project_id, count| [project_id, [unclosed[project_id].to_i, count - unclosed[project_id].to_i]] }
    end

    # プールから消す。使っているプロジェクトでは一覧から外して初期の印を to へ移し、課題（クローズしたものも）を to へ移す。
    # to は replacement_candidates のどれか。どのプロジェクトも使っていなければ要らない。消せなければ false
    def destroy_replacing_with(to)
      using = ProjectStatus.where(status: self)
      return false if using.exists? && !replacement_candidates.exists?(to&.id)

      transaction do
        # 関連（project_statuses）で読むと、destroy! の restrict が読んだ時の行を見て消せなくなる
        using.find_each do |project_status|
          project_status.destroy!
          ProjectStatus.find_by!(project_id: project_status.project_id, status: to).update!(initial: true) if project_status.initial?
        end
        # 課題の中身を直したのではないので、更新日時は変えない
        issues.update_all(status_id: to.id) if to
        destroy!
      end
      true
    end

    private

    def siblings
      Status.where(tenant_id:)
    end
  end
end
