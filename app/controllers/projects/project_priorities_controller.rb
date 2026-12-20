module Projects
  # プロジェクトの優先度の一覧（doc/issues.md の「優先度」）。
  # 足す（プールから選ぶか、プールに新しく作る）・外す・並べ替える・既定を替える
  class ProjectPrioritiesController < ApplicationController
    include ProjectContext

    before_action :open_project_settings
    before_action :set_project_priority, except: :create

    # 「優先度を追加」のダイアログから。mode が new ならプールに作って足し、そうでなければプールから選んで足す。
    # 作れなかったら、設定の画面をダイアログを開いたまま出し直す
    def create
      if params[:mode] == "new"
        priority = IssuePriority.new(params.expect(issue_priority: [:name]))
        unless @project.create_priority(priority)
          @issue_settings = Project::IssueSettings.new(@project, new_priority: priority)
          return render "projects/settings/show", layout: "project", status: :unprocessable_entity
        end
      else
        priority = IssuePriority.where.not(id: @project.project_priorities.select(:issue_priority_id)).find(params[:issue_priority_id])
        @project.add_priority!(priority)
      end
      redirect_to project_settings_path(@project, anchor: "project-priorities"), notice: t("messages.saved")
    end

    def destroy
      if @project.remove_priority(@project_priority)
        redirect_to project_settings_path(@project, anchor: "project-priorities"), notice: t("messages.saved")
      else
        redirect_to project_settings_path(@project, anchor: "project-priorities"), alert: t(".default")
      end
    end

    def move
      @project_priority.move!(params[:direction])
      redirect_to project_settings_path(@project, anchor: "project-priorities")
    end

    def make_default
      @project.make_default_priority!(@project_priority)
      redirect_to project_settings_path(@project, anchor: "project-priorities"), notice: t("messages.saved")
    end

    private

    def set_project_priority
      @project_priority = @project.project_priorities.find(params[:id])
    end
  end
end
