# プロジェクトが使う優先度の並び（doc/issues.md の「優先度」）。
# selected_by_default の付いた1つを、課題を作ったときに選んでおく
class ProjectPriority < ApplicationRecord
  include Positioned

  belongs_to :tenant
  belongs_to :project
  belongs_to :issue_priority

  delegate :name, to: :issue_priority

  private

  def siblings
    ProjectPriority.where(project_id:)
  end
end
