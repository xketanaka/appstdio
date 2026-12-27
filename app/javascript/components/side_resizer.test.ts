import { afterEach, beforeEach, describe, expect, test } from "vitest"
import { SideResizer } from "./side_resizer"

describe("<side-resizer>", () => {
  const html = `
    <side-resizer data-storage-key="test.side-width" data-min="260" data-max="480" data-default="300">
      <div>本文</div>
      <div role="separator" data-resize-handle tabindex="0"></div>
      <div>右の列</div>
    </side-resizer>`
  const element = () => document.querySelector<SideResizer>("side-resizer")!
  const handle = () => document.querySelector<HTMLElement>("[data-resize-handle]")!
  const press = (key: string) => {
    const event = new KeyboardEvent("keydown", { key, cancelable: true })
    handle().dispatchEvent(event)
    return event
  }

  beforeEach(() => {
    localStorage.clear()
  })

  afterEach(() => {
    document.body.innerHTML = ""
  })

  test("覚えた幅が無ければ既定の幅で始める", () => {
    document.body.innerHTML = html

    expect(element().width).toBe(300)
    expect(element().style.getPropertyValue("--side-width")).toBe("300px")
    expect(handle().getAttribute("aria-valuenow")).toBe("300")
  })

  test("覚えた幅で始める", () => {
    localStorage.setItem("test.side-width", "360")
    document.body.innerHTML = html

    expect(element().width).toBe(360)
  })

  test("左右の矢印キーで幅を変えて覚え、最小と最大で止める", () => {
    document.body.innerHTML = html

    expect(press("ArrowLeft").defaultPrevented).toBe(true)
    expect(element().width).toBe(320)
    expect(localStorage.getItem("test.side-width")).toBe("320")

    press("ArrowRight")
    press("ArrowRight")
    press("ArrowRight")
    press("ArrowRight")
    expect(element().width).toBe(260)

    for (let i = 0; i < 20; i++) press("ArrowLeft")
    expect(element().width).toBe(480)
  })

  test("ダブルクリックで既定の幅に戻す", () => {
    localStorage.setItem("test.side-width", "420")
    document.body.innerHTML = html

    handle().dispatchEvent(new MouseEvent("dblclick"))

    expect(element().width).toBe(300)
    expect(localStorage.getItem("test.side-width")).toBe("300")
  })

  test("ほかのキーは邪魔しない", () => {
    document.body.innerHTML = html

    expect(press("Tab").defaultPrevented).toBe(false)
    expect(element().width).toBe(300)
  })
})
