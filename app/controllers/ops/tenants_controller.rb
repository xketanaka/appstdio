module Ops
  # テナントの一覧と詳細、停止・再開。停止中のテナントの利用者側での扱いは doc/operators.md の「停止中のテナント」
  class TenantsController < BaseController
    def index
      @tenants = with_members_count(Tenant.all).order(:name)
    end

    def show
      @tenant = with_members_count(Tenant.includes(:suspended_by)).find(params[:id])
    end

    def confirm_suspend
      @tenant = Tenant.active.find(params[:id])
    end

    def suspend
      tenant = Tenant.active.find(params[:id])
      tenant.suspend!(by: current_operator)
      redirect_to ops_tenant_path(tenant), notice: t(".done")
    end

    def resume
      tenant = Tenant.suspended.find(params[:id])
      tenant.resume!
      redirect_to ops_tenant_path(tenant), notice: t(".done")
    end

    private

    # 所属ユーザ数には、利用者管理で削除した人を数えない
    def with_members_count(scope)
      scope
        .left_joins(:tenant_users)
        .select("tenants.*, COUNT(tenant_users.id) FILTER (WHERE tenant_users.status <> 'deleted') AS members_count")
        .group("tenants.id")
    end
  end
end
