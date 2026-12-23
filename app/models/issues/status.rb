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

    # プールから消す。使っているプロジェクトでは一覧の同じ位置を to に替え（すでにあればそちらを残し、初期の印を移す）、
    # 課題も to へ移す。どのプロジェクトも使っていなければ to は要らない
    def destroy_replacing_with(to)
      transaction do
        # 関連（project_statuses）で読むと、destroy! の restrict が読んだ時の行を見て消せなくなる
        ProjectStatus.where(status: self).find_each do |project_status|
          kept = ProjectStatus.find_by(project_id: project_status.project_id, status: to)
          if kept
            project_status.destroy!
            kept.update!(initial: true) if project_status.initial?
          else
            project_status.update!(status: to)
          end
        end
        issues.update_all(status_id: to.id, updated_at: Time.current) if to
        destroy!
      end
    end

    private

    def siblings
      Status.where(tenant_id:)
    end
  end
end
