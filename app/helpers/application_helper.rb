module ApplicationHelper
  include FormatUtils

  ROW_MENU_ITEM_CLASS = "block w-full cursor-pointer px-4 py-2 text-left hover:bg-canvas".freeze

  # 画面に出すシステム名。組織設定のタイトルラベルが無ければ（テナントに入る前も）プラットフォーム名
  def system_name(setting)
    setting&.title_label || Settings.platform_name
  end

  # アバターの画像の URL。未設定なら nil。一覧では includes(:avatar_attachment) で読んでおくこと
  def avatar_src(tenant_user)
    blob_id = tenant_user&.avatar_attachment&.blob_id
    avatar_path(tenant_user, blob_id) if blob_id
  end

  # 表の行の操作メニュー（doc/design.md の「表」）。縦三点のアイコンボタンから開き、中身はブロックで渡す。
  # render layout: で包むと、ブロックの中の lazy lookup が partial のキーを引くので、ヘルパーにしている。
  # data-dropdown を外すと外側クリックと Esc で閉じなくなる（application.ts が拾っている）
  def row_menu(label, &)
    tag.details(class: "relative", data: { dropdown: true }) do
      summary = tag.summary(aria: { label: }, title: label,
        class: "flex size-8 cursor-pointer list-none items-center justify-center rounded-full text-slate-600 hover:bg-slate-900/5 [&::-webkit-details-marker]:hidden") do
        tag.svg(viewBox: "0 0 24 24", fill: "currentColor", class: "size-4", aria: { hidden: true }) do
          safe_join([5, 12, 19].map { tag.circle(cx: 12, cy: it, r: 1.75) })
        end
      end
      summary + tag.div(class: "absolute right-0 z-10 mt-1 w-48 rounded-xl bg-white py-1.5 text-sm text-slate-800 shadow-lg ring-1 ring-slate-900/10", &)
    end
  end

  def row_menu_link(name, path, **)
    link_to name, path, class: ROW_MENU_ITEM_CLASS, **
  end

  def row_menu_button(name, path, **)
    button_to name, path, class: ROW_MENU_ITEM_CLASS, **
  end

  # 今の行では意味の無い操作（初期ステータスの行の「初期ステータスにする」など）。項目の並びをそろえるため、消さずに押せなくして出す
  def row_menu_disabled(name)
    tag.button(name, type: "button", disabled: true, class: "block w-full px-4 py-2 text-left text-slate-400")
  end

  # 並べ替えの「上へ」「下へ」。端の行では出さない
  def row_menu_move_buttons(path, first:, last:)
    buttons = []
    buttons << row_menu_button(t("actions.move_up"), path, method: :patch, params: { direction: "up" }) unless first
    buttons << row_menu_button(t("actions.move_down"), path, method: :patch, params: { direction: "down" }) unless last
    safe_join(buttons)
  end

  # ステータスのカテゴリのバッジ。既定のステータスとカテゴリは同じ名前（未着手・完了）があるので、分類であることを添える
  def issue_status_category(status)
    category = t("enums.issues/status.category.#{status.category}")
    tag.span(t("labels.issue_status_category", category:), class: "rounded-full bg-slate-100 px-2 py-0.5 text-xs text-slate-700")
  end
end
