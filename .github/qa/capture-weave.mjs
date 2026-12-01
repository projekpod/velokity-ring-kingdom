import assert from "node:assert/strict";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { join } from "node:path";
import { launch, openGame, watchErrors } from "./browser.mjs";

const [gameUrl, output] = process.argv.slice(2);
assert(gameUrl && output, "Usage: node .github/qa/capture-weave.mjs <Web QA index URL> <output directory>");
const fixture = await readFile(new URL("portal-fixture.js", import.meta.url), "utf8");
const catalog = JSON.parse(await readFile(new URL("../../data/levels/catalog.json", import.meta.url), "utf8"));
const boards = [225, 251, 174, 148, 197, 202, 264];
const motionBoard = 197;
const browser = await launch();

try {
  const page = await browser.newPage({ viewport: { width: 720, height: 1280 }, locale: "en-US" });
  const errors = watchErrors(page);
  const canvas = page.locator("canvas");
  await page.route("**/playgama-bridge.js", route =>
    route.fulfill({ contentType: "application/javascript", body: fixture }));
  await page.addInitScript(() => {
    localStorage.setItem("qa-portal:velokity-ring-kingdom-save-qa", JSON.stringify({
      version: 6, unlocked_level: 300, settings: { language: "en" },
    }));
  });
  await mkdir(output, { recursive: true });

  const url = new URL(gameUrl);
  url.searchParams.set("qa_level", boards[0]);
  await openGame(page, url, "title");
  await page.mouse.click(360, 997);

  async function openBoard(level, phase) {
    await page.evaluate(([level, phase]) => {
      const url = new URL(location.href);
      url.searchParams.set("qa_level", level);
      if (phase) url.searchParams.set("qa_weave", phase);
      else url.searchParams.delete("qa_weave");
      history.replaceState(null, "", url);
      delete document.documentElement.dataset.velokityQaWeave;
    }, [level, phase]);
    await page.mouse.click(137, 85);
  }

  async function waitForBoard(level) {
    await page.waitForFunction(level => {
      const state = document.documentElement.dataset;
      return state.velokityQaScreen === "board" && state.velokityQaLevel === String(level)
        && state.velokityQaStatus === "playing" && state.velokityQaBusy === "false";
    }, level, { timeout: 30_000 });
  }

  async function capture(name) {
    const png = await canvas.screenshot();
    assert.equal(png.readUInt32BE(16), 720);
    assert.equal(png.readUInt32BE(20), 1280);
    await writeFile(join(output, `${name}.png`), png);
  }

  for (const [index, level] of boards.entries()) {
    if (index > 0) await openBoard(level);
    await waitForBoard(level);
    await capture(`level-${level}-rest`);
  }

  const ring = catalog.levels[motionBoard - 1].rings[7];
  const point = angle => ({
    x: 60 + ring.center[0] + Math.cos(angle) * ring.radius,
    y: 430 + ring.center[1] + Math.sin(angle) * ring.radius,
  });
  const start = point(5 * Math.PI / 3);
  for (const phase of ["drag", "slide"]) {
    await openBoard(motionBoard, phase);
    await waitForBoard(motionBoard);
    if (phase === "drag") {
      const end = point(5 * Math.PI / 3 + Math.PI / 18);
      await page.mouse.move(start.x, start.y);
      await page.mouse.down();
      await page.mouse.move(end.x, end.y);
    } else {
      await page.mouse.click(start.x, start.y);
    }
    await page.waitForFunction(phase => document.documentElement.dataset.velokityQaWeave === phase,
      phase, { timeout: 30_000 });
    const offset = Number(await page.locator("html").getAttribute("data-velokity-qa-weave-offset"));
    assert(offset >= 0.20 && offset <= (phase === "drag" ? 0.45 : 0.60));
    await capture(`level-${motionBoard}-${phase}`);
    if (phase === "drag") await page.mouse.up();
    console.log(`Captured ${phase} at ${offset} steps from the logical detent`);
  }
  assert.deepEqual(errors, [], "Ring weave capture logged browser errors or warnings");
  console.log("Captured seven resting boards and two moving boards at 720×1280");
} finally {
  await browser.close();
}
