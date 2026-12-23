module Projects
  # プロジェクトで使うステータスの一覧（doc/issues.md の「プロジェクトのステータス設定」）。
  # 足す（プールから選ぶか、プールに新しく作る）・外す・並べ替える・初期ステータスを替える
  class ProjectIssueStatusesController < ApplicationController
    include ProjectContext

    before_action :open_project_settings
    before_action :project_issues_enabled_required
    before_action :set_project_issue_status, except: :create

    # 「ステータスを追加」のダイアログから。mode が new ならプールに作って足し、そうでなければプールから選んで足す。
    # 作れなかったら、設定の画面をダイアログを開いたまま出し直す
    def create
      if params[:mode] == "new"
        status = Issues::Status.new(params.expect(issues_status: [:name, :category, :description]))
        unless @project.create_issue_status(status)
          @issue_settings = Issues::ProjectSettings.new(@project, new_status: status)
          return render "projects/settings/show", layout: "project", status: :unprocessable_entity
        end
      else
        status = Issues::Status.where.not(id: @project.project_issue_statuses.select(:status_id)).find(params[:status_id])
        @project.add_issue_status!(status)
      end
      redirect_to project_settings_path(@project, anchor: "project-statuses"), notice: t("messages.saved")
    end

    def destroy
      if @project.remove_issue_status(@project_issue_status)
        redirect_to project_settings_path(@project, anchor: "project-statuses"), notice: t("messages.saved")
      else
        redirect_to project_settings_path(@project, anchor: "project-statuses"), alert: t(".initial")
      end
    end

    def move
      @project_issue_status.move!(params[:direction])
      redirect_to project_settings_path(@project, anchor: "project-statuses")
    end

    def make_initial
      @project.make_initial_issue_status!(@project_issue_status)
      redirect_to project_settings_path(@project, anchor: "project-statuses"), notice: t("messages.saved")
    end

    private

    def set_project_issue_status
      @project_issue_status = @project.project_issue_statuses.find(params[:id])
    end
  end
end
