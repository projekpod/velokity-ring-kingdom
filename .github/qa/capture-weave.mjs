import assert from "node:assert/strict";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { join } from "node:path";
import { captureCanvas, dragRing, launch, openGame, watchErrors } from "./browser.mjs";

const [gameUrl, output, restLevels] = process.argv.slice(2);
assert(gameUrl && output, "Usage: node .github/qa/capture-weave.mjs <Web QA index URL> <output directory> [comma-separated rest levels]");
const fixture = await readFile(new URL("portal-fixture.js", import.meta.url), "utf8");
const catalog = JSON.parse(await readFile(new URL("../../data/levels/catalog.json", import.meta.url), "utf8"));
const boards = restLevels ? restLevels.split(",").map(Number) : [225, 251, 174, 148, 197, 202, 264];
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
      mechanic_tips: { gear: true, double_gap: true, chain: true, ice: true, key_lock: true },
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
    const png = await captureCanvas(page, canvas);
    assert.equal(png.readUInt32BE(16), 720);
    assert.equal(png.readUInt32BE(20), 1280);
    await writeFile(join(output, `${name}.png`), png);
  }

  for (const [index, level] of boards.entries()) {
    if (index > 0) await openBoard(level);
    await waitForBoard(level);
    await capture(`level-${level}-rest`);
  }

  if (!restLevels) {
    const board = catalog.levels[motionBoard - 1];
    const ringId = board.rings.findIndex(ring => !ring.ice && ring.lock === undefined);
    assert(ringId >= 0);
    for (const phase of ["drag", "slide"]) {
      await openBoard(motionBoard, phase);
      await waitForBoard(motionBoard);
      // A partial detent can be captured while held and while springing back.
      await dragRing(page, board, ringId, 1, { detents: phase === "drag" ? 0.37 : 0.63, hold: true });
      if (phase === "slide") {
        await page.evaluate(() => new Promise(resolve => {
          requestAnimationFrame(() => requestAnimationFrame(() => requestAnimationFrame(resolve)));
        }));
        await page.mouse.up();
      }
      await page.waitForFunction(phase => document.documentElement.dataset.velokityQaWeave === phase,
        phase, { timeout: 30_000 });
      const offset = Number(await page.locator("html").getAttribute("data-velokity-qa-weave-offset"));
      assert(offset >= 0.20 && offset <= (phase === "drag" ? 0.45 : 0.60));
      await capture(`level-${motionBoard}-${phase}`);
      if (phase === "drag") await page.mouse.up();
      console.log(`Captured ${phase} at ${offset} steps from the logical detent`);
    }
  }
  assert.deepEqual(errors, [], "Ring weave capture logged browser errors or warnings");
  console.log(`Captured ${boards.length} resting boards${restLevels ? "" : " and two moving boards"} at 720×1280`);
} finally {
  await browser.close();
}
