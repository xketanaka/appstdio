module Projects
  # プロジェクトの「設定」から、ステータスのプールのステータスを直す・消す。このプロジェクトだけが使っている間に限る。
  # カテゴリは変えられない（テナントの管理者だけ。doc/issues.md の「ステータスのプール」）。
  # 作るのは「ステータスを追加」のダイアログ（Projects::ProjectStatusesController#create）
  class IssueStatusesController < ApplicationController
    include ProjectContext

    before_action :open_project_settings
    before_action :set_status
    layout "project"

    def edit
    end

    def update
      if @status.update(params.expect(issue_status: [:name, :description]))
        redirect_to project_settings_path(@project, anchor: "project-statuses"), notice: t("messages.saved")
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if @project.delete_status(@status)
        redirect_to project_settings_path(@project, anchor: "project-statuses"), notice: t("messages.deleted")
      else
        redirect_to edit_project_issue_status_path(@project, @status), alert: t(".initial")
      end
    end

    private

    def set_status
      @status = IssueStatus.find(params[:id])
      raise ActiveRecord::RecordNotFound unless @status.used_only_by?(@project)
    end
  end
end
