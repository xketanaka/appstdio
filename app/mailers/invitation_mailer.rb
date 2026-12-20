class InvitationMailer < ApplicationMailer
  helper FormatUtils

  # 利用者の追加・再送で送る招待のメール（TenantUser#send_invitation!）。token があればパスワードを決める
  # URL（新しいアカウント）を、無ければログインの URL（組織の選択から参加する）を書く。
  # inviter_name が無い（運営者画面がテナントを作って招待した）ときは、招待した人を書かない
  def invitation(to:, tenant_name:, title_label:, inviter_name:, token:, expires_at:)
    @tenant_name = tenant_name
    @target = if title_label
      t(".target_with_system", platform: Settings.platform_name, system: title_label, tenant: tenant_name)
    else
      t(".target", platform: Settings.platform_name, tenant: tenant_name)
    end
    @body = inviter_name ? t(".body", inviter: inviter_name, target: @target) : t(".body_without_inviter", target: @target)
    @new_account = token.present?
    @url = @new_account ? invitation_url(token) : login_url
    @expires_at = expires_at
    mail(to:, subject: t(".subject", target: @target))
  end
end
