# プロジェクトの「設定」の課題管理設定に出すもの。ステータスと優先度の一覧と、それぞれ足せるもの
# （プールにあって一覧に無いもの）。直す・消すを出すのは、このプロジェクトだけが使っているステータス。
# 設定の画面と、ステータスを足し損ねて同じ画面を出し直すときの両方で使う
class Project::IssueSettings
  attr_reader :project_statuses, :own_status_ids, :available_statuses, :project_priorities, :available_priorities, :new_status

  # new_status は「ステータスを追加」のダイアログで新しく作るもの。作れなかったときは、その入力と誤りを渡す
  def initialize(project, new_status: IssueStatus.new(category: "open"))
    @project_statuses = project.project_statuses.includes(:issue_status).to_a
    status_ids = @project_statuses.map(&:issue_status_id)
    usage = ProjectStatus.where(issue_status_id: status_ids).group(:issue_status_id).count
    @own_status_ids = status_ids.select { usage[it] == 1 }.to_set
    @available_statuses = IssueStatus.where.not(id: status_ids).ordered.to_a

    @project_priorities = project.project_priorities.includes(:issue_priority).to_a
    @available_priorities = IssuePriority.where.not(id: @project_priorities.map(&:issue_priority_id)).ordered.to_a

    @new_status = new_status
  end
end
