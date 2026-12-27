import "~/components/avatar_cropper"
import "~/components/label_input"
import "~/components/pick_list"
import "~/components/parent_picker"
import "~/components/side_resizer"
import { observeLoadMore } from "~/components/load_more"

const closeDropdowns = (except: Element | null) => {
  document.querySelectorAll<HTMLDetailsElement>("details[data-dropdown][open]").forEach((dropdown) => {
    if (dropdown !== except) dropdown.open = false
  })
}

const drawer = () => document.querySelector<HTMLDialogElement>("[data-drawer]")

document.addEventListener("click", (event) => {
  if (!(event.target instanceof Element)) return

  closeDropdowns(event.target.closest("details[data-dropdown]"))

  if (event.target.closest("[data-drawer-open]")) {
    drawer()?.showModal()
  } else if (event.target.closest("[data-drawer-close]")) {
    drawer()?.close()
  } else if (event.target.matches("[data-drawer]")) {
    // dialog 自身がクリック対象になるのは backdrop を押したとき
    drawer()?.close()
  }
})

// 絞り込みのチェックボックスなど、変えたらすぐ送るもの
document.addEventListener("change", (event) => {
  if (event.target instanceof HTMLInputElement && event.target.matches("[data-auto-submit]")) {
    event.target.form?.requestSubmit()
  }
})

document.addEventListener("keydown", (event) => {
  // dialog の Esc は showModal が面倒を見るので、ここはプルダウンだけ
  if (event.key === "Escape") closeDropdowns(null)
})

// ダイアログの中の入力の誤りで出し直した画面は、ダイアログを開いたまま出す。
// open 属性で開くとモーダルにならない（backdrop・フォーカスの閉じ込めが付かない）ので、showModal で開く
document.querySelectorAll<HTMLDialogElement>("dialog[data-show-on-load]").forEach((dialog) => dialog.showModal())

observeLoadMore()
