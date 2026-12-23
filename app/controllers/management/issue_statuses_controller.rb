module Management
  # ステータスのプールの追加・編集・削除・並べ替え。カテゴリを変えられるのはここ（テナントの管理者）だけ
  class IssueStatusesController < BaseController
    before_action :issues_enabled_required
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

    # プロジェクトが使っていれば、代わりのステータス（to_id）を選ぶ画面を通ってから消す
    def destroy
      to = Issues::Status.where.not(id: @status.id).find_by(id: params[:to_id])
      return redirect_to confirm_destroy_management_issue_status_path(@status) if to.nil? && @status.project_statuses.exists?

      @status.destroy_replacing_with(to)
      redirect_to management_issue_settings_path, notice: t("messages.deleted")
    end

    def confirm_destroy
      @project_count = @status.project_statuses.count
      @issue_count = @status.issues.count
      @choices = Issues::Status.where.not(id: @status.id).ordered.map { [it.name, it.id] }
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
