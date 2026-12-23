module Management
  class TenantSettingsController < BaseController
    before_action :set_settings

    def show
    end

    def edit
    end

    def update
      attributes = params.expect(tenant_setting: [:title_label, :title_color, :logo, :invitation_expiry_days])
      attributes[:title_color] = nil if params[:use_default_color] == "1"
      attributes[:logo] = nil if params[:remove_logo] == "1"
      @setting.assign_attributes(attributes)
      @setting.projects_enabled = params[:projects_enabled] == "1"
      @files_setting.enabled = params[:files_enabled] == "1"
      @files_setting.version_retention_days = params[:version_retention_days].presence
      @issues_setting.enabled = params[:issues_enabled] == "1"
      @issues_setting.author_can_delete = params[:issues_author_can_delete] == "1"

      if @setting.save_with(@files_setting, @issues_setting)
        # 利用しないにしてもプロジェクトのグループの状態は変えないので、残っているものを知らせる
        if @setting.saved_change_to_projects_enabled?(to: false) && (count = Project.active.count).positive?
          flash[:warn] = t(".active_projects_remain", count:)
        end
        redirect_to management_tenant_setting_path, notice: t("messages.saved")
      else
        render :edit, status: :unprocessable_entity
      end
    end

    private

    def set_settings
      # current_tenant.setting はヘッダーが使う。同じオブジェクトだと、検証に
      # 失敗して編集画面を出し直したときに保存前の値がヘッダーに出る
      @setting = TenantSetting.find_by!(tenant: current_tenant)
      @files_setting = Files::Setting.find_by!(tenant: current_tenant)
      @issues_setting = Issues::Setting.find_by!(tenant: current_tenant)
    end
  end
end
