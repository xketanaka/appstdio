# 利用者のプロジェクトの画面（doc/projects.md の「プロジェクトの画面」）に共通の準備
module ProjectContext
  extend ActiveSupport::Concern

  included do
    before_action :projects_enabled_required
  end

  private

  def projects_enabled_required
    raise ActiveRecord::RecordNotFound unless current_tenant.setting.projects_enabled?
  end

  # プロジェクトの中の画面（layouts/project）を開く。開けるのは、参加しているものと internal のもの。
  # 開いた記録を残し、帯に出すもの（最近開いたプロジェクト、「設定」を出すか）を用意する
  def open_project(id)
    @project = Project.accessible_by(current_tenant_user).includes(:group).find(id)
    ProjectVisit.record!(tenant_user: current_tenant_user, project: @project)
    @recent_projects = ProjectVisit.recent_projects(current_tenant_user).to_a
    @manageable = @project.manageable_by?(current_tenant_user)
  end
end
