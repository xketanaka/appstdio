module Projects
  # プロジェクトの「設定」から、ステータスのプールのステータスを直す・消す。このプロジェクトだけが使っている間に限る。
  # カテゴリは変えられない（テナントの管理者だけ。doc/issues.md の「ステータスのプール」）。
  # 作るのは「ステータスを追加」のダイアログ（Projects::ProjectIssueStatusesController#create）
  class IssueStatusesController < ApplicationController
    include ProjectContext

    before_action :open_project_settings
    before_action :project_issues_enabled_required
    before_action :set_status
    layout "project"

    def edit
    end

    def update
      if @status.update(params.expect(issues_status: [:name, :description]))
        redirect_to project_settings_path(@project, anchor: "project-statuses"), notice: t("messages.saved")
      else
        render :edit, status: :unprocessable_entity
      end
    end

    # このプロジェクトの課題が使っていれば、移す先（to_id）を選ぶ画面を通ってから消す
    def destroy
      if @project.project_issue_statuses.find_by!(status: @status).initial?
        return redirect_to edit_project_issue_status_path(@project, @status), alert: t(".initial")
      end

      to = @project.project_issue_statuses.where.not(status: @status).find_by(status_id: params[:to_id])&.status
      if @project.delete_issue_status(@status, to:)
        redirect_to project_settings_path(@project, anchor: "project-statuses"), notice: t("messages.deleted")
      else
        redirect_to confirm_destroy_project_issue_status_path(@project, @status)
      end
    end

    def confirm_destroy
      issues = @project.issues.where(status: @status)
      @issue_count = issues.count
      @closed_count = @issue_count - issues.unclosed.count
      @choices = @project.project_issue_statuses.where.not(status: @status).includes(:status).map { [it.name, it.status_id] }
    end

    private

    # 一覧に無いものは 404。ほかのプロジェクトも使っているものは、設定の画面に戻して理由を知らせる
    # （行のメニューには、直せないものの「編集」も出しているため）
    def set_status
      @status = Issues::Status.where(id: @project.project_issue_statuses.select(:status_id)).find(params[:id])
      return if @status.used_only_by?(@project)

      redirect_to project_settings_path(@project, anchor: "project-statuses"), alert: t("projects.issue_statuses.shared")
    end
  end
end
