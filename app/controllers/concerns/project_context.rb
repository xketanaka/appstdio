# 利用者のプロジェクトの画面（doc/projects.md の「プロジェクトの画面」）に共通の準備
module ProjectContext
  extend ActiveSupport::Concern

  included do
    before_action :projects_enabled_required
    helper_method :project_manageable?, :recent_projects
  end

  private

  def projects_enabled_required
    raise ActiveRecord::RecordNotFound unless current_tenant.setting.projects_enabled?
  end

  # プロジェクトの中の画面（layouts/project）を開く。開けるのは、参加しているものと internal のもの
  def open_project(id)
    @project = Project.accessible_by(current_tenant_user).includes(:group).find(id)
    ProjectVisit.record!(tenant_user: current_tenant_user, project: @project)
  end

  # プロジェクトの「設定」の画面を開く。開けるのは、プロジェクト管理者とテナントの管理者
  def open_project_settings
    open_project(params[:project_id])
    raise ActiveRecord::RecordNotFound unless project_manageable?
  end

  def project_manageable?
    @project.manageable_by?(current_tenant_user)
  end

  # 開いた記録（open_project の record!）より後に呼ぶ。先に呼ぶと、今開いたプロジェクトが入らない
  def recent_projects
    ProjectVisit.recent_projects(current_tenant_user)
  end
end
