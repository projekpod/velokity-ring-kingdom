import assert from "node:assert/strict";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { join } from "node:path";
import { launch, openGame, watchErrors } from "./browser.mjs";

const [baseUrl, output] = process.argv.slice(2);
assert(baseUrl && output, "Usage: node .github/qa/capture.mjs <base-url> <output-dir>");
const portalFixture = await readFile(new URL("./portal-fixture.js", import.meta.url), "utf8");
const browser = await launch();
const portrait = { width: 720, height: 1280 };
const landscape = { width: 1280, height: 800 };

async function waitForBoard(page, status, moves) {
  await page.waitForFunction(([status, moves]) => {
    const state = document.documentElement.dataset;
    return state.velokityQaScreen === "board" && state.velokityQaStatus === status
      && state.velokityQaMoves === String(moves);
  }, [status, moves], { timeout: 10_000 });
}

async function captureDemo(page, canvas) {
  const click = (x, y) => canvas.click({ position: { x, y } });
  await click(360, 997); // Play
  await waitForBoard(page, "playing", 3);
  await writeFile(join(output, "board-start.png"), await canvas.screenshot());

  // Drag the blue ring clockwise. Moving 12° leaves it at its initial step.
  await page.mouse.move(614, 683);
  await page.mouse.down();
  await page.mouse.move(612, 705, { steps: 4 });
  assert.equal(await page.locator("html").getAttribute("data-velokity-qa-moves"), "3");
  await page.mouse.move(594, 746, { steps: 6 });
  await waitForBoard(page, "playing", 2);
  await page.mouse.up();

  await click(614, 683);
  await click(614, 683);
  await waitForBoard(page, "lost", 0);
  await click(583, 85); // Restart
  await waitForBoard(page, "playing", 3);

  await click(106, 683); // Gold and linked red ring release together.
  await waitForBoard(page, "playing", 2);
  await click(360, 896);
  await click(360, 896); // Purple releases, then blue follows.
  await waitForBoard(page, "won", 0);
  await writeFile(join(output, "board-win.png"), await canvas.screenshot());
  await click(137, 85); // Title
  await page.waitForFunction(() => document.documentElement.dataset.velokityQaScreen === "title");
}

async function verifyTouch() {
  const page = await browser.newPage({
    viewport: { width: 360, height: 640 },
    locale: "en-US",
    hasTouch: true,
    isMobile: true,
    deviceScaleFactor: 1,
  });
  const errors = watchErrors(page);
  const canvas = page.locator("canvas");
  try {
    await page.route("**/playgama-bridge.js", route =>
      route.fulfill({ contentType: "application/javascript", body: portalFixture }));
    await openGame(page, new URL("web-qa/index.html", baseUrl), "title");
    await canvas.tap({ position: { x: 180, y: 499 } });
    await waitForBoard(page, "playing", 3);
    // Touch 23 CSS px inside the visible ring's centerline.
    await canvas.tap({ position: { x: 284, y: 342 } });
    await waitForBoard(page, "playing", 2);
    assert.deepEqual(errors, [], "Touch gameplay logged errors or warnings");
    console.log("Verified touch gameplay");
  } finally {
    await page.close();
  }
}

async function capture({ name, viewport, locale, qa, bridge }) {
  const page = await browser.newPage({ viewport, locale, deviceScaleFactor: 1 });
  const errors = watchErrors(page);
  const canvas = page.locator("canvas");
  try {
    if (bridge !== "bundled") {
      await page.route("**/playgama-bridge.js", route => route.fulfill({
        contentType: "application/javascript",
        body: bridge === "fixture" ? portalFixture : "",
      }));
    }
    const path = qa ? "web-qa/index.html" : "web/index.html?qa=title";
    const url = new URL(path, baseUrl);
    await openGame(page, url, qa ? "title" : null);
    const renderer = await canvas.evaluate(element => {
      const gl = element.getContext("webgl2");
      const info = gl?.getExtension("WEBGL_debug_renderer_info");
      return info ? gl.getParameter(info.UNMASKED_RENDERER_WEBGL) : null;
    });
    assert.match(renderer ?? "", /SwiftShader/i);
    assert.equal(await page.locator("html").getAttribute("data-velokity-qa-locale"), qa ? "en" : null);
    const screenshot = await canvas.screenshot();
    assert(screenshot.length > 5000 && screenshot.length < 1_000_000, "Unexpected screenshot size");
    await writeFile(join(output, `${name}.png`), screenshot);
    if (qa && bridge === "fixture") {
      await captureDemo(page, canvas);
      // The fixture supplies English despite the device locale, then stores the user's choice.
      await canvas.click({ position: { x: 360, y: 1128 } });
      await page.waitForFunction(() => window.velokityPortalFixture.saved()?.settings.language === "id");
      await page.waitForFunction(() => document.documentElement.dataset.velokityQaLocale === "id");
      await writeFile(join(output, "title-id.png"), await canvas.screenshot());
      await openGame(page, url, "title");
      assert.equal(await page.locator("html").getAttribute("data-velokity-qa-locale"), "id");
    }
    assert.deepEqual(errors, [], "Web startup logged errors or warnings");
    console.log(`Verified ${name}`);
  } catch (error) {
    throw new Error(`QA failed for ${name}: ${errors.join("\n")}`, { cause: error });
  } finally {
    await page.close();
  }
}

try {
  await mkdir(output, { recursive: true });
  await capture({ name: "title-en", viewport: portrait, locale: "id-ID", qa: true, bridge: "fixture" });
  await capture({ name: "title-landscape", viewport: landscape, locale: "en-US", qa: false, bridge: "bundled" });
  await capture({ name: "title-no-bridge", viewport: portrait, locale: "en-US", qa: false, bridge: "missing" });
  await verifyTouch();
} finally {
  await browser.close();
}
