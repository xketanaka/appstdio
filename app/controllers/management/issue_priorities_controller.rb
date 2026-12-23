module Management
  # 優先度の追加・編集・削除・並べ替えと、既定の切り替え
  class IssuePrioritiesController < BaseController
    before_action :issues_enabled_required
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
    # プロジェクトが使っていれば、代わりの優先度（to_id）を選ぶ画面を通ってから消す
    def destroy
      raise ActiveRecord::RecordNotFound if @priority.selected_by_default?

      to = Issues::Priority.where.not(id: @priority.id).find_by(id: params[:to_id])
      return redirect_to confirm_destroy_management_issue_priority_path(@priority) if to.nil? && @priority.project_priorities.exists?

      @priority.destroy_replacing_with(to)
      redirect_to management_issue_settings_path, notice: t("messages.deleted")
    end

    def confirm_destroy
      raise ActiveRecord::RecordNotFound if @priority.selected_by_default?

      @project_count = @priority.project_priorities.count
      @issue_count = @priority.issues.count
      @choices = Issues::Priority.where.not(id: @priority.id).ordered.map { [it.name, it.id] }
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
