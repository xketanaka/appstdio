# ログインの総当たりを遅らせる（doc/accounts.md の「ログイン」）。利用者側と運営者画面の sessions に入れる。
# 同じ接続元から同じアカウントへの試行と、同じ接続元からのすべての試行を、別々に数える
module LoginRateLimiting
  extend ActiveSupport::Concern

  included do
    rate_limited = -> {
      flash.now[:alert] = t("messages.login_rate_limited")
      render :new, status: :too_many_requests
    }

    # 1つのアカウントへの総当たりを止める。メールアドレスは大文字小文字を区別しないので、そろえてから数える。
    # キャッシュにメールアドレスをそのまま残さないよう、ハッシュにする
    rate_limit to: 10, within: 3.minutes, only: :create, name: "account", with: rate_limited,
      by: -> { "#{request.remote_ip}:#{Digest::SHA256.hexdigest(params[:email].to_s.strip.downcase)}" }
    # アカウントを替えながら試すのを止める。大勢が同じ IP アドレスから使う環境でも掛からないよう多めにする
    rate_limit to: 100, within: 3.minutes, only: :create, name: "ip", with: rate_limited
  end
end
