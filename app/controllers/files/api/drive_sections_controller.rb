module Files
  module Api
    # 左ペインの「グループドライブ」「プロジェクトドライブ」の区分を開いたときの一覧（doc/files.md の
    # 「グループドライブ」）。並べるのは左ペインと同じドライブのルートで、ここには実際のフォルダが無い
    class DriveSectionsController < BaseController
      def show
        kind = GROUP_DRIVE_SECTIONS.fetch(params[:section])
        roots = listed_group_roots.select { it.drive.group.kind == kind }
        roots_by_group = roots.index_by { it.drive.group_id }
        entries = Group.sort_by_name_path(roots.map { it.drive.group }).map { |group, _| roots_by_group[group.id] }
        permissions = access.effective_permissions(entries)
        ActiveRecord::Associations::Preloader.new(records: entries, associations: :creator).call

        render json: { entries: entries.map { |node| entry_json(node, permissions[node]).merge(name: node_label(node)) } }
      end
    end
  end
end
