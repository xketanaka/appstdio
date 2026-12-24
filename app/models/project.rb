# プロジェクト。グループ（kind: project）と1対1で、名前・ラベル・メンバー・利用停止はグループのものを使う。
# プロジェクトにだけある項目が増えたら、この表に持たせる（doc/projects.md）
class Project < ApplicationRecord
  belongs_to :tenant
  belongs_to :group
  has_many :visits, class_name: "ProjectVisit"
  has_many :project_issue_statuses, -> { ordered }, class_name: "Issues::ProjectStatus", inverse_of: :project
  has_many :project_issue_priorities, -> { ordered }, class_name: "Issues::ProjectPriority", inverse_of: :project
  has_many :issues, class_name: "Issues::Issue"

  # private はメンバーだけ、internal はテナントの全員が使える。接頭辞が無いと、スコープ private が
  # クラス本体の private を上書きする
  enum :visibility, { private: "private", internal: "internal" }, prefix: true, validate: true

  delegate :name, :labels, :suspended?, :suspended_at, :suspended_by, to: :group

  scope :active, -> { joins(:group).merge(Group.active) }
  scope :suspended, -> { joins(:group).merge(Group.suspended) }
  # 参加している有効なプロジェクト。プロジェクトのグループには下位が無いので、直接のメンバーだけを見る
  scope :joined_by, ->(tenant_user) { active.where(group_id: GroupMember.where(tenant_user:).select(:group_id)) }
  # 中の画面を開ける有効なプロジェクト。参加しているものと、internal のもの
  scope :accessible_by, ->(tenant_user) { joined_by(tenant_user).or(active.visibility_internal) }

  # 一覧に出す人数（利用停止中の人は数えない）。グループの id ごと
  def self.member_counts(projects)
    GroupMember.without_suspended_users.where(group_id: projects.map(&:group_id)).group(:group_id).count
  end

  # 一覧に出すプロジェクト管理者の表示名。グループの id ごと
  def self.leader_names(projects)
    GroupMember.leader.without_suspended_users.where(group_id: projects.map(&:group_id)).includes(:tenant_user)
      .group_by(&:group_id).transform_values { |members| members.map { it.tenant_user.display_name }.sort }
  end

  # 新しいプロジェクト。グループは「プロジェクト」の下に置く（無ければ作る）
  def self.build(tenant:)
    new(tenant:, group: Group.new(tenant:, kind: :project, parent: Group.project_root_of!(tenant)))
  end

  # 名前とラベルをグループに保存する。作るときはプロジェクトの行も作る。保存できなければ false で、
  # グループの誤りをプロジェクトの誤りとして持たせる（名前の訳を「プロジェクト名」にするため）。
  # 設定（可視性・プロジェクトドライブを使うか・課題管理を使うか）は、渡したときだけ変える
  # 作るときは、ステータスと優先度の一覧に「新しいプロジェクトで使う」ものを入れる（テンプレートができるまでのつなぎ）。
  # 既定の優先度は、プールの既定。それが一覧に入らなければ最初のもの
  def save_with(name:, label_names:, visibility: self.visibility, drive_enabled: drive_enabled?, issues_enabled: issues_enabled?)
    group.name = name
    self.visibility = visibility
    self.issues_enabled = issues_enabled
    creating = new_record?
    transaction do
      unless group.save_with_labels(label_names) && valid?
        group.errors.each { it.attribute == :name ? errors.add(:name, it.type, **it.options) : errors.add(:base, it.message) }
        raise ActiveRecord::Rollback
      end
      save!
      if creating
        Issues::Status.where(used_by_new_projects: true).ordered.each { add_issue_status!(it) }
        priorities = Issues::Priority.where(used_by_new_projects: true).ordered.to_a
        default = priorities.find(&:selected_by_default?) || priorities.first
        priorities.each { add_issue_priority!(it, default: it == default) }
      end
      sync_drive!(drive_enabled:)
      true
    end
  end

  # ステータスの一覧の最後に足す。初期ステータスがまだ無ければ、足したものを初期ステータスにする
  def add_issue_status!(status)
    project_issue_statuses.new(tenant:, status:, initial: !project_issue_statuses.exists?(initial: true)).place_last.save!
  end

  # プールに新しいステータスを作り、この一覧に足す。作れなければ false（誤りはステータスに残る）
  def create_issue_status(status)
    status.tenant = tenant
    status.place_last
    transaction do
      raise ActiveRecord::Rollback unless status.save

      add_issue_status!(status)
      true
    end
  end

  # 初期ステータスを替える。初期ステータスはプロジェクトで1つ（部分一意インデックス）なので、先に今のものを外す
  def make_initial_issue_status!(project_issue_status)
    transaction do
      project_issue_statuses.where(initial: true).where.not(id: project_issue_status.id).update_all(initial: false)
      project_issue_status.update!(initial: true)
    end
  end

  # 一覧から外す。初期ステータスは外せない（別のものを初期にしてから外す）。このプロジェクトの課題が
  # 使っていれば、一覧の別のステータス to へ移してから外す。外せなければ false
  def remove_issue_status(project_issue_status, to: nil)
    status_id = project_issue_status.status_id
    return false if project_issue_status.initial?
    return false if issues.exists?(status_id:) && !project_issue_statuses.where.not(status_id:).exists?(status: to)

    transaction do
      # 課題の中身を直したのではないので、更新日時は変えない
      issues.where(status_id:).update_all(status_id: to.id) if to
      project_issue_status.destroy!
    end
    true
  end

  # 一覧から外し、プールからも消す。このプロジェクトだけが使っているステータスに限る。課題の移し方は
  # remove_issue_status と同じ。消せなければ false
  def delete_issue_status(status, to: nil)
    return false unless status.used_only_by?(self)

    transaction do
      raise ActiveRecord::Rollback unless remove_issue_status(project_issue_statuses.find_by!(status:), to:)

      status.destroy!
      true
    end
  end

  # 優先度の一覧の最後に足す。既定がまだ無ければ、足したものを既定にする
  def add_issue_priority!(priority, default: !project_issue_priorities.exists?(selected_by_default: true))
    project_issue_priorities.new(tenant:, priority:, selected_by_default: default).place_last.save!
  end

  # 既定の優先度を替える。既定はプロジェクトで1つ（部分一意インデックス）なので、先に今のものを外す
  def make_default_issue_priority!(project_issue_priority)
    transaction do
      project_issue_priorities.where(selected_by_default: true).where.not(id: project_issue_priority.id)
        .update_all(selected_by_default: false)
      project_issue_priority.update!(selected_by_default: true)
    end
  end

  # 優先度の一覧から外す。既定のものは外せない（別のものを既定にしてから外す）。外せなければ false
  # このプロジェクトの課題が使っていれば、一覧の別の優先度 to へ移してから外す
  def remove_issue_priority(project_issue_priority, to: nil)
    priority_id = project_issue_priority.priority_id
    return false if project_issue_priority.selected_by_default?
    return false if issues.exists?(priority_id:) && !project_issue_priorities.where.not(priority_id:).exists?(priority: to)

    transaction do
      # 課題の中身を直したのではないので、更新日時は変えない
      issues.where(priority_id:).update_all(priority_id: to.id) if to
      project_issue_priority.destroy!
    end
    true
  end

  # プロジェクトの中の「設定」から、設定だけを変える
  def update_settings(visibility:, drive_enabled: drive_enabled?, issues_enabled: issues_enabled?)
    self.visibility = visibility
    self.issues_enabled = issues_enabled
    transaction do
      raise ActiveRecord::Rollback unless save

      sync_drive!(drive_enabled:)
      true
    end
  end

  # プロジェクトドライブを使うか。まだドライブが無いものは、使う（初めて開いたときに作る）
  def drive_enabled?
    drive = Files::Drive.group_drive.find_by(group_id:)
    drive.nil? || drive.disabled_at.nil?
  end

  # 設定を変えられるか。テナントの管理者とプロジェクト管理者
  def manageable_by?(tenant_user)
    tenant_user.admin_or_owner? || GroupMember.leader.exists?(group_id:, tenant_user:)
  end

  # 利用停止・再開はグループに対して行う（グループ管理からはできない）
  def suspend!(by:)
    group.suspend!(by:)
  end

  def reactivation_blocker
    group.reactivation_blocker
  end

  def reactivate
    group.reactivate
  end

  # 課題の担当者の候補。プロジェクトを使える人全員（doc/issues.md の「実働メンバー」）で、メンバーを先に、
  # それぞれ表示名の順。利用停止中・削除済みの人は出さない
  def assignee_candidates
    member_ids = group.group_members.pluck(:tenant_user_id)
    users = visibility_internal? ? TenantUser.enrolled : TenantUser.enrolled.where(id: member_ids)
    users.to_a.sort_by { [member_ids.include?(it.id) ? 0 : 1, it.display_name, it.id] }
  end

  # 画面に並べるメンバー。プロジェクト管理者（グループ管理者）を先に、それぞれ表示名の順。利用停止中の人は出さない
  def listed_members
    group.group_members.without_suspended_users.includes(tenant_user: [:user, :avatar_attachment]).to_a
      .sort_by { |member| [member.leader? ? 0 : 1, member.tenant_user.display_name, member.id] }
  end

  # グループを消す。プロジェクトの行は外部キーの ON DELETE CASCADE で消える。ファイルの共有設定も同じ
  def destroy_with_group!
    group.destroy_with_cascades!
  end

  private

  # 使うかをドライブの disabled_at に写し、internal にしたらルートに「全員=編集者」の共有設定を足す。
  # private に戻したら、共有設定で変えていても消す（下のフォルダの「全員」への共有は残す）。
  # 可視性が変わったときだけ触るので、共有設定で外した「全員」を、名前の保存などで足し直すことはない
  def sync_drive!(drive_enabled:)
    drive = Files::Drive.group_drive.find_by(group_id:)
    return if drive.nil? && drive_enabled && !saved_change_to_visibility?

    root = drive ? drive.root : Files::Drive.group_root(group)
    root.drive.update!(disabled_at: drive_enabled ? nil : root.drive.disabled_at || Time.current)
    return unless saved_change_to_visibility?

    everyone = Group.everyone_of(tenant)
    if visibility_internal?
      root.permissions.find_or_create_by!(tenant:, group: everyone) { it.role = :editor }
    else
      root.permissions.where(group: everyone).delete_all
    end
  end
end
