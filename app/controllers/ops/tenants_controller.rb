module Ops
  # テナントの一覧・追加・詳細、停止・再開。停止中のテナントの利用者側での扱いは doc/operators.md の「停止中のテナント」
  class TenantsController < BaseController
    def index
      @tenants = with_members_count(Tenant.all).order(:name)
    end

    def show
      @tenant = with_members_count(Tenant.includes(:suspended_by)).find(params[:id])
    end

    def new
      @tenant = Tenant.new
    end

    def create
      attributes = params.expect(tenant: [:name, :owner_email, :owner_display_name])
      @tenant = Tenant.setup_with_owner(name: attributes[:name], owner_email: attributes[:owner_email].to_s,
        owner_display_name: attributes[:owner_display_name])

      if @tenant.persisted?
        redirect_to ops_tenant_path(@tenant), notice: t(".done", email: attributes[:owner_email])
      else
        render :new, status: :unprocessable_entity
      end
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
