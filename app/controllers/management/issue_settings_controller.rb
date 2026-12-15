module Management
  # 課題管理設定。ステータスのプールと優先度の一覧（doc/issues.md）
  class IssueSettingsController < BaseController
    before_action :projects_enabled_required

    def show
      @statuses = IssueStatus.ordered.to_a
      @status_usage = ProjectStatus.group(:issue_status_id).count
      @priorities = IssuePriority.ordered.to_a
      @priority_usage = ProjectPriority.group(:issue_priority_id).count
    end
  end
end
