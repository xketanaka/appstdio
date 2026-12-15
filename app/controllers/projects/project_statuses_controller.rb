module Projects
  # プロジェクトのステータスの一覧（doc/issues.md の「プロジェクトのステータス設定」）。
  # プールから選んで足す・外す・並べ替える・初期ステータスを替える
  class ProjectStatusesController < ApplicationController
    include ProjectContext

    before_action :open_project_settings
    before_action :set_project_status, except: :create

    def create
      status = IssueStatus.where.not(id: @project.project_statuses.select(:issue_status_id)).find(params[:issue_status_id])
      @project.add_status!(status)
      redirect_to project_settings_path(@project, anchor: "project-statuses"), notice: t("messages.saved")
    end

    def destroy
      if @project.remove_status(@project_status)
        redirect_to project_settings_path(@project, anchor: "project-statuses"), notice: t("messages.saved")
      else
        redirect_to project_settings_path(@project, anchor: "project-statuses"), alert: t(".initial")
      end
    end

    def move
      @project_status.move!(params[:direction])
      redirect_to project_settings_path(@project, anchor: "project-statuses")
    end

    def make_initial
      @project.make_initial!(@project_status)
      redirect_to project_settings_path(@project, anchor: "project-statuses"), notice: t("messages.saved")
    end

    private

    def set_project_status
      @project_status = @project.project_statuses.find(params[:id])
    end
  end
end
