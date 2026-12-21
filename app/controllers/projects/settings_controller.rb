module Projects
  # プロジェクトの中の「設定」（doc/projects.md の「プロジェクトの設定」）。開けるのは、プロジェクト管理者と
  # テナントの管理者。公開範囲などはプロジェクト管理の編集の画面でも同じ設定を変えられる。
  # 下半分の課題管理設定に、ステータスの一覧（Projects::ProjectIssueStatusesController）と優先度の一覧
  # （Projects::ProjectIssuePrioritiesController）を出す
  class SettingsController < ApplicationController
    include ProjectContext

    before_action :open_project_settings
    layout "project"

    def show
      @issue_settings = Issues::ProjectSettings.new(@project)
    end

    def update
      settings = params.fetch(:project, {})
      drive_enabled = ActiveModel::Type::Boolean.new.cast(settings[:drive_enabled])
      if @project.update_settings(visibility: settings[:visibility].to_s, drive_enabled:)
        redirect_to project_settings_path(@project), notice: t("messages.saved")
      else
        @issue_settings = Issues::ProjectSettings.new(@project)
        render :show, status: :unprocessable_entity
      end
    end
  end
end
