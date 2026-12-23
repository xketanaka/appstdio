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

  MARKDOWN_OPTIONS = {
    render: { hardbreaks: true, unsafe: false },
    extension: { autolink: true, table: true, strikethrough: true, tasklist: true, tagfilter: true },
  }.freeze
  MARKDOWN_TAGS = %w[h1 h2 h3 h4 h5 h6 p br hr a ul ol li input table thead tbody tr th td del em strong code pre blockquote].freeze
  MARKDOWN_ATTRIBUTES = %w[href type checked disabled start].freeze
  # 変換した HTML にはクラスを付けられないので、入れ物から子孫の要素を指して見た目を付ける
  MARKDOWN_CLASS = [
    "text-sm leading-relaxed break-words [&>*+*]:mt-3",
    "[&_h1]:text-lg [&_h1]:font-medium [&_h2]:text-lg [&_h2]:font-medium [&_h3]:font-semibold [&_h4]:font-semibold",
    "[&_a]:text-primary-700 [&_a]:underline",
    "[&_ul]:list-disc [&_ul]:pl-6 [&_ol]:list-decimal [&_ol]:pl-6 [&_li]:my-0.5 [&_li:has(>input)]:list-none",
    "[&_blockquote]:border-l-4 [&_blockquote]:border-slate-200 [&_blockquote]:pl-3 [&_blockquote]:text-slate-600",
    "[&_code]:rounded-md [&_code]:bg-slate-100 [&_code]:px-1 [&_code]:text-xs",
    "[&_pre]:overflow-x-auto [&_pre]:rounded-xl [&_pre]:bg-slate-100 [&_pre]:p-3 [&_pre_code]:bg-transparent [&_pre_code]:p-0",
    "[&_hr]:border-slate-100 [&_table]:border-collapse",
    "[&_th]:border [&_th]:border-slate-100 [&_th]:border-b-slate-200 [&_th]:bg-canvas [&_th]:px-2 [&_th]:py-1 [&_th]:text-left",
    "[&_th]:font-medium [&_td]:border [&_td]:border-slate-100 [&_td]:px-2 [&_td]:py-1",
  ].join(" ").freeze

  # Markdown（GFM）を HTML にする（課題の本文など）。GitHub の課題と同じく、改行はそのまま改行にし、URL はリンクにする。
  # 書かれた生の HTML は commonmarker が捨て、残りも許したタグと属性だけにする
  def markdown(text)
    html = Commonmarker.to_html(text, options: MARKDOWN_OPTIONS, plugins: { syntax_highlighter: nil })
    tag.div(sanitize(html, tags: MARKDOWN_TAGS, attributes: MARKDOWN_ATTRIBUTES), class: MARKDOWN_CLASS)
  end

  # ステータスのカテゴリのバッジ。既定のステータスとカテゴリは同じ名前（未着手・完了）があるので、分類であることを添える
  def issue_status_category(status)
    category = t("enums.issues/status.category.#{status.category}")
    tag.span(t("labels.issue_status_category", category:), class: "rounded-full bg-slate-100 px-2 py-0.5 text-xs text-slate-700")
  end
end
