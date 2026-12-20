# プロジェクトの「設定」の課題管理設定に出すもの。ステータスと優先度の一覧と、それぞれ足せるもの
# （プールにあって一覧に無いもの）。設定の画面と、足し損ねて同じ画面を出し直すときの両方で使う
class Project::IssueSettings
  attr_reader :project_statuses, :available_statuses, :new_status, :project_priorities, :available_priorities, :new_priority

  # new_status・new_priority は、追加のダイアログで新しく作るもの。作れなかったときは、その入力と誤りを渡す
  def initialize(project, new_status: IssueStatus.new(category: "open"), new_priority: IssuePriority.new)
    @project_statuses = project.project_statuses.includes(:issue_status).to_a
    @available_statuses = IssueStatus.where.not(id: @project_statuses.map(&:issue_status_id)).ordered.to_a
    @new_status = new_status

    @project_priorities = project.project_priorities.includes(:issue_priority).to_a
    @available_priorities = IssuePriority.where.not(id: @project_priorities.map(&:issue_priority_id)).ordered.to_a
    @new_priority = new_priority
  end
end
