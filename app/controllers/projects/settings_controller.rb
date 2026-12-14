module Projects
  # プロジェクトの中の「設定」（doc/projects.md の「プロジェクトの設定」）。開けるのは、プロジェクト管理者と
  # テナントの管理者。プロジェクト管理の編集の画面でも同じ設定を変えられる
  class SettingsController < ApplicationController
    include ProjectContext

    before_action do
      open_project(params[:project_id])
      raise ActiveRecord::RecordNotFound unless project_manageable?
    end
    layout "project"

    def show
    end

    def update
      settings = params.fetch(:project, {})
      drive_enabled = ActiveModel::Type::Boolean.new.cast(settings[:drive_enabled])
      if @project.update_settings(visibility: settings[:visibility].to_s, drive_enabled:)
        redirect_to project_settings_path(@project), notice: t("messages.saved")
      else
        render :show, status: :unprocessable_entity
      end
    end
  end
end
