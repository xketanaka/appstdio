// 本文の右に置く列の幅を、間のつまみで変えられるようにする。変えた幅はブラウザ（localStorage）に覚える。
//
// <side-resizer data-storage-key="issues.side-width" data-min="260" data-max="480" data-default="300"
//               class="md:grid md:grid-cols-[minmax(0,1fr)_40px_var(--side-width,300px)]">
//   <div>本文</div>
//   <div role="separator" data-resize-handle tabindex="0" aria-orientation="vertical" aria-label="...">...</div>
//   <div>右の列</div>
// </side-resizer>
//
// 幅は要素の --side-width に入れるだけで、列の組み方はビューの class が決める。
// JavaScript が無いときは var() の既定の幅で並ぶ

// 本文の列に最低限残す幅。つまみを広げても、これより本文を狭くしない
const MAIN_MIN = 320
const HANDLE_WIDTH = 40
const KEY_STEP = 20

export class SideResizer extends HTMLElement {
  #width = 0
  #drag?: { x: number, width: number, scale: number }
  #handle?: HTMLElement

  connectedCallback() {
    const handle = this.querySelector<HTMLElement>("[data-resize-handle]")
    if (this.#handle || !handle) return
    this.#handle = handle

    handle.setAttribute("aria-valuemin", String(this.#min))
    handle.setAttribute("aria-valuemax", String(this.#max))
    this.#apply(this.#stored ?? this.#default, false)

    handle.addEventListener("pointerdown", (event) => {
      if (event.button !== 0) return
      handle.setPointerCapture(event.pointerId)
      // 画面が拡大縮小されていても、指の動きと幅の変化を合わせる
      const scale = this.getBoundingClientRect().width / this.offsetWidth || 1
      this.#drag = { x: event.clientX, width: this.#width, scale }
    })
    handle.addEventListener("pointermove", (event) => {
      if (!this.#drag) return
      this.#apply(this.#drag.width + (this.#drag.x - event.clientX) / this.#drag.scale)
    })
    const end = () => {
      this.#drag = undefined
    }
    handle.addEventListener("pointerup", end)
    handle.addEventListener("pointercancel", end)
    handle.addEventListener("dblclick", () => this.#apply(this.#default))
    handle.addEventListener("keydown", (event) => {
      // 右の列はつまみの右にあるので、左へ動かすと広がる
      const step = { ArrowLeft: KEY_STEP, ArrowRight: -KEY_STEP }[event.key]
      if (step === undefined) return
      event.preventDefault()
      this.#apply(this.#width + step)
    })
  }

  get width(): number {
    return this.#width
  }

  get #min(): number {
    return Number(this.dataset.min ?? 260)
  }

  get #max(): number {
    return Number(this.dataset.max ?? 480)
  }

  get #default(): number {
    return Number(this.dataset.default ?? 300)
  }

  get #stored(): number | undefined {
    const key = this.dataset.storageKey
    const value = key ? Number(localStorage.getItem(key)) : NaN
    return Number.isFinite(value) && value > 0 ? value : undefined
  }

  #apply(width: number, save = true) {
    // 画面が狭いときは、本文に MAIN_MIN を残せる幅までに抑える（幅が測れないときは max まで）
    const room = this.offsetWidth > 0 ? this.offsetWidth - HANDLE_WIDTH - MAIN_MIN : this.#max
    const max = Math.max(this.#min, Math.min(this.#max, room))
    this.#width = Math.round(Math.min(max, Math.max(this.#min, width)))
    this.style.setProperty("--side-width", `${this.#width}px`)
    this.#handle!.setAttribute("aria-valuenow", String(this.#width))
    const key = this.dataset.storageKey
    if (save && key) {
      try {
        localStorage.setItem(key, String(this.#width))
      } catch {
        // 保存できない（容量・プライベートブラウズ）ときは、その画面の中だけで効かせる
      }
    }
  }
}

if (!customElements.get("side-resizer")) customElements.define("side-resizer", SideResizer)
