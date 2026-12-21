module Ops
  class SessionsController < BaseController
    skip_before_action :operator_login_required, only: [:new, :create]
    # パスワードの総当たりを遅らせる。数えるのは IP アドレスごと（利用者側と同じ）
    rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
      flash.now[:alert] = t("messages.login_rate_limited")
      render :new, status: :too_many_requests
    }

    def new
      redirect_to ops_root_path if current_operator
    end

    def create
      # 応答の速さから登録の有無が分からないよう authenticate_by で照合し（利用者側と同じ）、状態はその後で見る。
      # 先に active で絞ると、停止中の人はパスワードを照合しない分だけ速く返り、停止中だと分かってしまう
      operator = Operator.authenticate_by(email: params[:email].to_s.strip, password: params[:password].to_s)

      if operator&.active?
        start_operator_session(operator)
        redirect_to(session.delete(:ops_return_to) || ops_root_path, notice: t("messages.logged_in"))
      else
        # 停止中の運営者が正しいパスワードを入れた場合も同じ応答にする
        flash.now[:alert] = t("messages.login_failure")
        render :new, status: :unprocessable_entity
      end
    end

    def destroy
      reset_session
      redirect_to ops_login_path, notice: t("messages.logged_out")
    end
  end
end
