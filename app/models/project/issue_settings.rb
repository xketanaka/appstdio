# プロジェクトの「設定」の課題管理設定に出すもの。ステータスと優先度の一覧と、それぞれ足せるもの
# （プールにあって一覧に無いもの）。設定の画面と、ステータスを足し損ねて同じ画面を出し直すときの両方で使う
class Project::IssueSettings
  attr_reader :project_statuses, :available_statuses, :project_priorities, :available_priorities, :new_status

  # new_status は「ステータスを追加」のダイアログで新しく作るもの。作れなかったときは、その入力と誤りを渡す
  def initialize(project, new_status: IssueStatus.new(category: "open"))
    @project_statuses = project.project_statuses.includes(:issue_status).to_a
    @available_statuses = IssueStatus.where.not(id: @project_statuses.map(&:issue_status_id)).ordered.to_a

    @project_priorities = project.project_priorities.includes(:issue_priority).to_a
    @available_priorities = IssuePriority.where.not(id: @project_priorities.map(&:issue_priority_id)).ordered.to_a

    @new_status = new_status
  end
end
