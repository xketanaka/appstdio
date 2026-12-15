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
  await expect(page.getByRole("heading", { name: "設定" })).toBeVisible()
  await page.getByLabel("社内に公開").check()
  await page.getByRole("button", { name: "保存" }).click()

  await expect(page.getByRole("status")).toBeVisible()
  await expect(page.getByLabel("社内に公開")).toBeChecked()
})
