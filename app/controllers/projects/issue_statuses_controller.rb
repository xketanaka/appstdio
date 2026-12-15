module Projects
  # プロジェクトの「設定」から、ステータスのプールに新しいステータスを作る・直す・消す。
  # 作ったものはこのプロジェクトの一覧に足す。直す・消すのは、このプロジェクトだけが使っている間に限る。
  # カテゴリは作るときに決め、その後はテナントの管理者だけが変えられる（doc/issues.md の「ステータスのプール」）
  class IssueStatusesController < ApplicationController
    include ProjectContext

    before_action :open_project_settings
    before_action :set_status, except: [:new, :create]
    layout "project"

    def new
      @status = IssueStatus.new(category: "open")
    end

    def create
      @status = IssueStatus.new(params.expect(issue_status: [:name, :category, :description]))

      if @project.create_status(@status)
        redirect_to project_settings_path(@project, anchor: "project-statuses"), notice: t("messages.saved")
      else
        render :new, status: :unprocessable_entity
      end
    end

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
