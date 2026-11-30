# 結合テストで、ログインできる利用者を作ってログインする。権限は呼ぶ側に書く（doc/architecture.md の「テストのデータ」）
module LoginHelper
  PASSWORD = "password1234".freeze

  # テナントに有効な所属を持つ利用者を、新しいアカウントで作って所属を返す
  def create_member(tenant, email:, display_name:, role:)
    user = User.create!(email:, password: PASSWORD)
    TenantContext.switch(tenant:) { TenantUser.create!(tenant:, user:, display_name:, role:, status: :active) }
  end

  # ログインする。user は User か TenantUser（その所属のアカウントでログインする）。
  # 所属が1つだけなら組織の選択を自動で通るので、そのテナントに入ったところまで進む
  def login(user)
    user = user.user if user.is_a?(TenantUser)
    post login_path, params: { email: user.email, password: PASSWORD }
    follow_redirect!
    follow_redirect!
  end

  # 有効な運営者を作る（運営者画面のテスト）
  def create_operator(email:, display_name:)
    Operator.create!(email:, password: PASSWORD, display_name:, status: :active)
  end

  # 運営者画面にログインする
  def login_as_operator(operator)
    post ops_login_path, params: { email: operator.email, password: PASSWORD }
  end
end
