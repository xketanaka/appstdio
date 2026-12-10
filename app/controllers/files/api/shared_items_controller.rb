module Files
  module Api
    class SharedItemsController < BaseController
      def index
        entries = access.shared_items.sort_by { |node| [node.folder? ? 0 : 1, node_label(node)] }
        permissions = access.effective_permissions(entries)
        ActiveRecord::Associations::Preloader.new(records: entries, associations: :creator).call

        # ドライブのルートは、名前（root）ではなくドライブの名前で出す
        render json: { entries: entries.map { |node| entry_json(node, permissions[node]).merge(name: node_label(node)) } }
      end
    end
  end
end
