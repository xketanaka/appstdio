# 利用者がプロジェクトを最後に開いた日時。帯の「プロジェクト」のメニューに最近開いたものを出すのと、
# メニューの「プロジェクト」で前回のプロジェクトをそのまま開くのに使う
class ProjectVisit < ApplicationRecord
  RECENT_LIMIT = 5
  RESUME_WITHIN = 1.day

  belongs_to :tenant
  belongs_to :tenant_user
  belongs_to :project

  def self.record!(tenant_user:, project:)
    upsert(
      { tenant_id: project.tenant_id, tenant_user_id: tenant_user.id, project_id: project.id, visited_at: Time.current },
      unique_by: [:tenant_user_id, :project_id],
    )
  end

  # 最近開いた順の、今も開けるプロジェクト（Project.accessible_by）
  def self.recent_projects(tenant_user)
    Project.accessible_by(tenant_user).includes(:group)
      .joins(:visits).merge(where(tenant_user:))
      .order(visited_at: :desc).limit(RECENT_LIMIT)
  end

  # メニューの「プロジェクト」で、選ばせずにそのまま開くプロジェクト。最後に開いてから時間が経っていれば無し
  def self.resume_project(tenant_user)
    recent_projects(tenant_user).merge(where(visited_at: RESUME_WITHIN.ago..)).first
  end
end
