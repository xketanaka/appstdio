module Projects
  # プロジェクトの「設定」から、優先度のプールの優先度を直す・消す。このプロジェクトだけが使っている間に限る。
  # 作るのは「優先度を追加」のダイアログ（Projects::ProjectPrioritiesController#create）
  class IssuePrioritiesController < ApplicationController
    include ProjectContext

    before_action :open_project_settings
    before_action :set_priority
    layout "project"

    def edit
    end

    def update
      if @priority.update(params.expect(issue_priority: [:name]))
        redirect_to project_settings_path(@project, anchor: "project-priorities"), notice: t("messages.saved")
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if @project.delete_priority(@priority)
        redirect_to project_settings_path(@project, anchor: "project-priorities"), notice: t("messages.deleted")
      else
        redirect_to edit_project_issue_priority_path(@project, @priority), alert: t(".default")
      end
    end

    private

    # 一覧に無いものは 404。ほかのプロジェクトも使っているものは、設定の画面に戻して理由を知らせる
    # （行のメニューには、直せないものの「編集」も出しているため）
    def set_priority
      @priority = IssuePriority.where(id: @project.project_priorities.select(:issue_priority_id)).find(params[:id])
      return if @priority.used_only_by?(@project)

      redirect_to project_settings_path(@project, anchor: "project-priorities"), alert: t("projects.issue_priorities.shared")
    end
  end
end
