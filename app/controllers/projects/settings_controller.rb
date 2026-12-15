module Projects
  # プロジェクトの中の「設定」（doc/projects.md の「プロジェクトの設定」）。開けるのは、プロジェクト管理者と
  # テナントの管理者。公開範囲などはプロジェクト管理の編集の画面でも同じ設定を変えられる。
  # 下半分にステータスの一覧（Projects::ProjectStatusesController）を出す
  class SettingsController < ApplicationController
    include ProjectContext

    before_action :open_project_settings
    layout "project"

    def show
      prepare_statuses
    end

    def update
      settings = params.fetch(:project, {})
      drive_enabled = ActiveModel::Type::Boolean.new.cast(settings[:drive_enabled])
      if @project.update_settings(visibility: settings[:visibility].to_s, drive_enabled:)
        redirect_to project_settings_path(@project), notice: t("messages.saved")
      else
        prepare_statuses
        render :show, status: :unprocessable_entity
      end
    end

    private

    # ステータスの一覧と、足せるもの（プールにあって一覧に無いもの）。
    # 直す・消すを出すのは、このプロジェクトだけが使っているステータス
    def prepare_statuses
      @project_statuses = @project.project_statuses.includes(:issue_status).to_a
      status_ids = @project_statuses.map(&:issue_status_id)
      usage = ProjectStatus.where(issue_status_id: status_ids).group(:issue_status_id).count
      @own_status_ids = status_ids.select { usage[it] == 1 }.to_set
      @available_statuses = IssueStatus.where.not(id: status_ids).ordered.to_a
    end
  end
end
