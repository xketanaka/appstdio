# 利用者のプロジェクトの画面（doc/projects.md の「プロジェクトの画面」）。開けるのは、参加している
# 有効なプロジェクトと、internal のもの。テナントの管理者・オーナーでも、参加していない private のものは開けない
class ProjectsController < ApplicationController
  include ProjectContext

  def index
    @joined = Project.joined_by(current_tenant_user).includes(:group).order("groups.name", "groups.id").to_a
    @internal = Project.active.visibility_internal.where.not(id: @joined.map(&:id)).includes(:group)
      .order("groups.name", "groups.id").to_a
  end

  def resume
    project = ProjectVisit.resume_project(current_tenant_user)
    redirect_to project ? project_path(project) : projects_path
  end

  def show
    open_project(params[:id])
    @labels = @project.labels.order(:name).pluck(:name)
    @members = @project.listed_members
    render layout: "project"
  end
end
