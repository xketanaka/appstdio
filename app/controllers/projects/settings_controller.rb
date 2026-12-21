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
      @issue_settings = Issues::ProjectSettings.new(@project) if project_issues_enabled?
    end

    def update
      settings = params.fetch(:project, {})
      boolean = ActiveModel::Type::Boolean.new
      attributes = { visibility: settings[:visibility].to_s, drive_enabled: boolean.cast(settings[:drive_enabled]) }
      # 組織で課題管理を利用しないときは欄を出さないので、送られてこなければ変えない
      attributes[:issues_enabled] = boolean.cast(settings[:issues_enabled]) if settings.key?(:issues_enabled)
      if @project.update_settings(**attributes)
        redirect_to project_settings_path(@project), notice: t("messages.saved")
      else
        @issue_settings = Issues::ProjectSettings.new(@project) if project_issues_enabled?
        render :show, status: :unprocessable_entity
      end
    end
  end
end
