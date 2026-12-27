import { expect, test } from "@playwright/test"
import { login, scenario, type User } from "./support"

let data: { sato: User }

test.beforeAll(() => {
  data = scenario<typeof data>("projects")
})

test("メニューからプロジェクトを選んで開き、帯の「プロジェクト」で切り替え、次はメニューから前回のプロジェクトが開く", async ({ page }) => {
  await login(page, data.sato)
  await page.getByRole("button", { name: "メニューを開く" }).click()
  await page.getByRole("link", { name: "プロジェクト" }).click()
  await expect(page.getByRole("heading", { name: "プロジェクトを選択してください" })).toBeVisible()
  await page.getByRole("link", { name: "社内改善" }).click()
  await expect(page.locator("#header-context")).toHaveText(/社内改善/)

  await page.goto("/projects")
  await page.getByRole("link", { name: "新製品開発" }).click()
  await expect(page.getByRole("heading", { name: "新製品開発" })).toBeVisible()

  const rail = page.getByRole("navigation", { name: "プロジェクトのメニュー" })
  await rail.getByLabel("プロジェクトを切り替える").click()
  const switcher = page.locator("#project-switcher")
  await expect(switcher.getByRole("link", { name: "新製品開発" })).toHaveAttribute("aria-current", "page")
  await switcher.getByRole("link", { name: "社内改善" }).click()
  await expect(page.getByRole("heading", { name: "社内改善" })).toBeVisible()

  await page.goto("/")
  await page.getByRole("button", { name: "メニューを開く" }).click()
  await page.getByRole("link", { name: "プロジェクト" }).click()
  await expect(page.getByRole("heading", { name: "社内改善" })).toBeVisible()
})

test("プロジェクト管理者は、帯の「設定」から公開範囲を変える", async ({ page }) => {
  await login(page, data.sato)
  await page.goto("/projects")
  await page.getByRole("link", { name: "新製品開発" }).click()

  await page.getByRole("navigation", { name: "プロジェクトのメニュー" }).getByRole("link", { name: "設定" }).click()
  await expect(page.getByRole("heading", { name: "設定", exact: true })).toBeVisible()
  await page.getByLabel("社内に公開").check()
  await page.getByRole("button", { name: "保存" }).click()

  await expect(page.getByRole("status")).toBeVisible()
  await expect(page.getByLabel("社内に公開")).toBeChecked()
})

test("プロジェクト管理者は、「設定」で新しいステータスを作り、行のメニューから初期ステータスにする", async ({ page }) => {
  await login(page, data.sato)
  await page.goto("/projects")
  await page.getByRole("link", { name: "新製品開発" }).click()
  await page.getByRole("navigation", { name: "プロジェクトのメニュー" }).getByRole("link", { name: "設定" }).click()

  await page.getByRole("button", { name: "ステータスを追加" }).click()
  const dialog = page.getByRole("dialog", { name: "ステータスを追加" })
  await dialog.getByLabel("新しいステータスを登録する").check()
  await dialog.getByLabel("名前").fill("受付")
  await dialog.getByRole("button", { name: "追加する" }).click()

  const statuses = page.locator("#project-statuses")
  await expect(statuses.getByRole("row").last()).toContainText("受付")
  await statuses.getByLabel("受付 の操作").click()
  await statuses.getByRole("button", { name: "初期ステータスにする" }).click()
  // 行の名前の欄（操作のメニューは除く）に印が出る
  await expect(statuses.getByRole("row").last().getByRole("cell").first()).toContainText("初期ステータス")
  await expect(statuses.getByRole("row").first().getByRole("cell").first()).not.toContainText("初期ステータス")
})

test("帯の「課題」から課題を追加し、詳細で本文を Markdown で読み、2列目で一覧の見方を切り替える", async ({ page }) => {
  await login(page, data.sato)
  await page.goto("/projects")
  await page.getByRole("link", { name: "新製品開発" }).click()
  await page.getByRole("navigation", { name: "プロジェクトのメニュー" }).getByRole("link", { name: "課題" }).click()
  await expect(page.getByRole("heading", { name: "未完了" })).toBeVisible()

  await page.getByRole("link", { name: "課題を追加" }).click()
  await page.getByLabel("タイトル").fill("ログイン画面が崩れる")
  await page.getByLabel("本文").fill("## 手順\n1. ログイン画面を開く\n2. 幅を狭める")
  await page.getByLabel("担当者").selectOption({ label: "佐藤さん" })
  await page.getByRole("button", { name: "追加する" }).click()

  await expect(page.getByRole("status")).toHaveText("#1 を追加しました。")
  await expect(page.locator("#issue-description").getByRole("heading", { name: "手順" })).toBeVisible()
  await expect(page.locator("#issue-description").getByRole("listitem")).toHaveCount(2)

  // 右の列の幅はつまみで変えられ、開き直しても覚えている
  const handle = page.getByRole("separator", { name: "右の列の幅" })
  await handle.press("ArrowLeft")
  await handle.press("ArrowLeft")
  await expect(handle).toHaveAttribute("aria-valuenow", "340")
  await page.reload()
  await expect(handle).toHaveAttribute("aria-valuenow", "340")

  const views = page.locator("#side-pane")
  await views.getByRole("link", { name: "自分の担当" }).click()
  await expect(page.getByRole("heading", { name: "自分の担当" })).toBeVisible()
  await expect(page.locator("#issues").getByRole("link", { name: "ログイン画面が崩れる" })).toBeVisible()
})

test("「ステータスを追加」のダイアログで、既存から選ぶか新しく登録するかを切り替え、外したステータスを選び直す", async ({ page }) => {
  await login(page, data.sato)
  await page.goto("/projects")
  await page.getByRole("link", { name: "新製品開発" }).click()
  await page.getByRole("navigation", { name: "プロジェクトのメニュー" }).getByRole("link", { name: "設定" }).click()

  const statuses = page.locator("#project-statuses")
  await statuses.getByLabel("対応済み の操作").click()
  await statuses.getByRole("button", { name: "一覧から外す" }).click()
  await expect(statuses.getByRole("table")).not.toContainText("対応済み")

  await page.getByRole("button", { name: "ステータスを追加" }).click()
  const dialog = page.getByRole("dialog", { name: "ステータスを追加" })
  // 足せるものがあれば、既存から選ぶほうが選ばれている。選んだほうの欄だけを出す
  await expect(dialog.getByLabel("既存のステータスから選ぶ")).toBeChecked()
  await expect(dialog.getByLabel("名前")).toBeHidden()
  await dialog.getByLabel("新しいステータスを登録する").check()
  await expect(dialog.getByLabel("名前")).toBeVisible()
  await expect(dialog.getByRole("combobox", { name: "ステータス" })).toBeHidden()

  await dialog.getByLabel("既存のステータスから選ぶ").check()
  await dialog.getByRole("combobox", { name: "ステータス" }).selectOption({ label: "対応済み（進行中）" })
  await dialog.getByRole("button", { name: "追加する" }).click()
  await expect(statuses.getByRole("row").last()).toContainText("対応済み")
})
