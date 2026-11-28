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
      // The fixture supplies English despite the device locale, then stores the user's choice.
      await canvas.click({ position: { x: 360, y: 1039 } });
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
} finally {
  await browser.close();
}
