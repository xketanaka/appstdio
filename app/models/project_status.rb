# プロジェクトが使うステータスの並び（doc/issues.md の「プロジェクトのステータス設定」）。
# initial の付いた1つが、課題を作ったときのステータス
class ProjectStatus < ApplicationRecord
  include Positioned

  belongs_to :tenant
  belongs_to :project
  belongs_to :issue_status

  delegate :name, :category, :description, to: :issue_status

  private

  def siblings
    ProjectStatus.where(project_id:)
  end
end
