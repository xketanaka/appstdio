module Projects
  # プロジェクトで使う優先度の一覧（doc/issues.md の「優先度」）。
  # プールから選んで足す・外す・並べ替える・既定を替える。プールに作るのはテナントの管理者だけ
  class ProjectIssuePrioritiesController < ApplicationController
    include ProjectContext

    before_action :open_project_settings
    before_action :project_issues_enabled_required
    before_action :set_project_issue_priority, except: :create
    layout "project"

    def create
      priority = Issues::Priority.where.not(id: @project.project_issue_priorities.select(:priority_id)).find(params[:priority_id])
      @project.add_issue_priority!(priority)
      redirect_to project_settings_path(@project, anchor: "project-priorities"), notice: t("messages.saved")
    end

    # このプロジェクトの課題が使っていれば、移す先（to_id）を選ぶ画面を通ってから外す
    def destroy
      if @project_issue_priority.selected_by_default?
        return redirect_to project_settings_path(@project, anchor: "project-priorities"), alert: t(".default")
      end

      to = @project.project_issue_priorities.where.not(id: @project_issue_priority.id).find_by(priority_id: params[:to_id])&.priority
      if @project.remove_issue_priority(@project_issue_priority, to:)
        redirect_to project_settings_path(@project, anchor: "project-priorities"), notice: t("messages.saved")
      else
        redirect_to confirm_destroy_project_project_issue_priority_path(@project, @project_issue_priority)
      end
    end

    def confirm_destroy
      issues = @project.issues.where(priority_id: @project_issue_priority.priority_id)
      @issue_count = issues.count
      @closed_count = @issue_count - issues.unclosed.count
      @choices = @project.project_issue_priorities.where.not(id: @project_issue_priority.id).includes(:priority)
        .map { [it.name, it.priority_id] }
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
