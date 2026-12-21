module Management
  # ステータスのプールの追加・編集・削除・並べ替え。カテゴリを変えられるのはここ（テナントの管理者）だけ
  class IssueStatusesController < BaseController
    before_action :projects_enabled_required
    before_action :set_status, except: [:new, :create]

    def new
      @status = Issues::Status.new(category: "open")
    end

    def create
      @status = Issues::Status.new(tenant: current_tenant, **status_params).place_last

      if @status.save
        redirect_to management_issue_settings_path, notice: t("messages.saved")
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      if @status.update(status_params)
        redirect_to management_issue_settings_path, notice: t("messages.saved")
      else
        render :edit, status: :unprocessable_entity
      end
    end

    # どのプロジェクトも使っていないものだけ消せる。課題ができたら、移り先を選ばせる（doc/issues.md）
    def destroy
      if @status.destroy
        redirect_to management_issue_settings_path, notice: t("messages.deleted")
      else
        redirect_to edit_management_issue_status_path(@status), alert: t(".in_use")
      end
    end

    def move
      @status.move!(params[:direction])
      redirect_to management_issue_settings_path
    end

    private

    def set_status
      @status = Issues::Status.find(params[:id])
    end

    def status_params
      params.expect(issues_status: [:name, :category, :description, :used_by_new_projects])
    end
  end
end
