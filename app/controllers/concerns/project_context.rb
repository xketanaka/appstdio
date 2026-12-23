# 利用者のプロジェクトの画面（doc/projects.md の「プロジェクトの画面」）に共通の準備
module ProjectContext
  extend ActiveSupport::Concern

  included do
    before_action :projects_enabled_required
    helper_method :project_manageable?, :project_issues_enabled?, :recent_projects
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

  # このプロジェクトで課題管理を使うか。組織で利用しないときは、プロジェクトの設定にかかわらず使わない。
  # 保存できずに設定の画面を出し直すときに、保存していない入力で決めないよう、DB の値を見る
  def project_issues_enabled?
    current_tenant.issues_enabled? && @project.issues_enabled_in_database
  end

  # 課題管理の画面と操作に。open_project より後に置く
  def project_issues_enabled_required
    raise ActiveRecord::RecordNotFound unless project_issues_enabled?
  end

  # 開いた記録（open_project の record!）より後に呼ぶ。先に呼ぶと、今開いたプロジェクトが入らない
  def recent_projects
    ProjectVisit.recent_projects(current_tenant_user)
  end
end
