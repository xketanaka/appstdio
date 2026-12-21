module Management
  class BaseController < ApplicationController
    layout "management"

    before_action :tenant_admin_required
    helper_method :menu_item

    # 管理メニューで開いているものとして示す項目。ステータス・優先度の追加や編集は課題管理設定の中
    def menu_item
      controller_name.in?(%w[issue_statuses issue_priorities]) ? "issue_settings" : controller_name
    end

    def tenant_admin_required
      render_not_found unless current_tenant_user.admin_or_owner?
    end

    # プロジェクト管理の画面は、プロジェクト機能を利用するテナントだけ
    def projects_enabled_required
      render_not_found unless current_tenant.setting.projects_enabled?
    end

    # 課題管理設定の画面は、課題管理を利用するテナントだけ
    def issues_enabled_required
      render_not_found unless current_tenant.issues_enabled?
    end

    def render_not_found
      render file: Rails.root.join("public/404.html"), status: :not_found, layout: false
    end
  end
end
