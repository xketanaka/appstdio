module Management
  # 優先度の追加・編集・削除・並べ替えと、既定の切り替え
  class IssuePrioritiesController < BaseController
    before_action :projects_enabled_required
    before_action :set_priority, except: [:new, :create]

    def new
      @priority = Issues::Priority.new
    end

    def create
      @priority = Issues::Priority.new(tenant: current_tenant, **priority_params).place_last

      if @priority.save
        redirect_to management_issue_settings_path, notice: t("messages.saved")
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      if @priority.update(priority_params)
        redirect_to management_issue_settings_path, notice: t("messages.saved")
      else
        render :edit, status: :unprocessable_entity
      end
    end

    # 既定のもの（新しいプロジェクトでの既定）は消せない。別のものを既定にしてから消す。
    # どのプロジェクトも使っていないものだけ消せる。課題ができたら、移り先を選ばせる（doc/issues.md）
    def destroy
      raise ActiveRecord::RecordNotFound if @priority.selected_by_default?

      if @priority.destroy
        redirect_to management_issue_settings_path, notice: t("messages.deleted")
      else
        redirect_to edit_management_issue_priority_path(@priority), alert: t(".in_use")
      end
    end

    def move
      @priority.move!(params[:direction])
      redirect_to management_issue_settings_path
    end

    def make_default
      @priority.make_default!
      redirect_to management_issue_settings_path, notice: t("messages.saved")
    end

    private

    def set_priority
      @priority = Issues::Priority.find(params[:id])
    end

    def priority_params
      params.expect(issues_priority: [:name, :used_by_new_projects])
    end
  end
end
