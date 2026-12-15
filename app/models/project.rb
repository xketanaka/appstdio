# プロジェクト。グループ（kind: project）と1対1で、名前・ラベル・メンバー・利用停止はグループのものを使う。
# プロジェクトにだけある項目が増えたら、この表に持たせる（doc/projects.md）
class Project < ApplicationRecord
  belongs_to :tenant
  belongs_to :group
  has_many :visits, class_name: "ProjectVisit"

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
  # 設定（可視性・プロジェクトドライブを使うか）は、渡したときだけ変える
  def save_with(name:, label_names:, visibility: self.visibility, drive_enabled: drive_enabled?)
    group.name = name
    self.visibility = visibility
    transaction do
      unless group.save_with_labels(label_names) && valid?
        group.errors.each { it.attribute == :name ? errors.add(:name, it.type, **it.options) : errors.add(:base, it.message) }
        raise ActiveRecord::Rollback
      end
      save!
      sync_drive!(drive_enabled:)
      true
    end
  end

  # プロジェクトの中の「設定」から、設定だけを変える
  def update_settings(visibility:, drive_enabled:)
    self.visibility = visibility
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
