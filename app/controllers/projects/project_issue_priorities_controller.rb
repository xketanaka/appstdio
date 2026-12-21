module Projects
  # プロジェクトで使う優先度の一覧（doc/issues.md の「優先度」）。
  # プールから選んで足す・外す・並べ替える・既定を替える。プールに作るのはテナントの管理者だけ
  class ProjectIssuePrioritiesController < ApplicationController
    include ProjectContext

    before_action :open_project_settings
    before_action :project_issues_enabled_required
    before_action :set_project_issue_priority, except: :create

    def create
      priority = Issues::Priority.where.not(id: @project.project_issue_priorities.select(:priority_id)).find(params[:priority_id])
      @project.add_issue_priority!(priority)
      redirect_to project_settings_path(@project, anchor: "project-priorities"), notice: t("messages.saved")
    end

    def destroy
      if @project.remove_issue_priority(@project_issue_priority)
        redirect_to project_settings_path(@project, anchor: "project-priorities"), notice: t("messages.saved")
      else
        redirect_to project_settings_path(@project, anchor: "project-priorities"), alert: t(".default")
      end
    end

    def move
      @project_issue_priority.move!(params[:direction])
      redirect_to project_settings_path(@project, anchor: "project-priorities")
    end

    def make_default
      @project.make_default_issue_priority!(@project_issue_priority)
      redirect_to project_settings_path(@project, anchor: "project-priorities"), notice: t("messages.saved")
    end

    private

    def set_project_issue_priority
      @project_issue_priority = @project.project_issue_priorities.find(params[:id])
    end
  end
end
