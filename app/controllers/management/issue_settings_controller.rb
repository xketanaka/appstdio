module Management
  # 課題管理設定。ステータスのプールと優先度の一覧（doc/issues.md）
  class IssueSettingsController < BaseController
    before_action :projects_enabled_required

    def show
      @statuses = Issues::Status.ordered.to_a
      @status_usage = Issues::ProjectStatus.group(:status_id).count
      @priorities = Issues::Priority.ordered.to_a
      @priority_usage = Issues::ProjectPriority.group(:priority_id).count
    end
  end
end
