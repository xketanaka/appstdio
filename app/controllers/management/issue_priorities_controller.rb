module Management
  # 優先度の追加・編集・削除・並べ替えと、既定の切り替え
  class IssuePrioritiesController < BaseController
    before_action :projects_enabled_required
    before_action :set_priority, except: [:new, :create]

    def new
      @priority = IssuePriority.new
    end

    def create
      @priority = IssuePriority.new(tenant: current_tenant, **priority_params).place_last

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

    # 既定のものは消せない（課題を作るときに選んでおくものが無くなる）。別のものを既定にしてから消す
    def destroy
      raise ActiveRecord::RecordNotFound if @priority.selected_by_default?

      @priority.destroy!
      redirect_to management_issue_settings_path, notice: t("messages.deleted")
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
      @priority = IssuePriority.find(params[:id])
    end

    def priority_params
      params.expect(issue_priority: [:name])
    end
  end
end
