import type { Page } from "@playwright/test";
import { expect, test } from "./test";

// Tests of a spec start with the number of its scenario, like
// "US1-2 shows the error". The reviewer sees the names next to the pictures.
// The picture is taken at the end, so end each test on the screen to show.

async function expectNoSidewaysScroll(page: Page) {
  expect(await page.evaluate(() => document.documentElement.scrollWidth - window.innerWidth)).toBeLessThanOrEqual(0);
}

test("the start page fits the screen and its link works by keyboard", async ({ page }) => {
  await page.goto("/");
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("Your app is running");
  await expectNoSidewaysScroll(page);
  await page.keyboard.press("Tab");
  await expect(page.getByRole("link", { name: "Read the docs" })).toBeFocused();
});

test("an unknown address shows a page with a way back", async ({ page }) => {
  const response = await page.goto("/nope");
  expect(response?.status()).toBe(404);
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("Page not found");
  await expectNoSidewaysScroll(page);
  await expect(page.getByRole("link", { name: "Go to the start page" })).toHaveAttribute("href", "/");
});
