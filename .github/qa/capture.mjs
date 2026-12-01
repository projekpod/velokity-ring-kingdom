import assert from "node:assert/strict";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { join } from "node:path";
import { launch, openGame, watchErrors } from "./browser.mjs";

const [baseUrl, output] = process.argv.slice(2);
assert(baseUrl && output, "Usage: node .github/qa/capture.mjs <base-url> <output-dir>");
const portalFixture = await readFile(new URL("./portal-fixture.js", import.meta.url), "utf8");
const catalog = JSON.parse(await readFile(new URL("../../data/levels/catalog.json", import.meta.url), "utf8"));
const browser = await launch();
const portrait = { width: 720, height: 1280 };
const landscape = { width: 1280, height: 800 };

async function waitForScreen(page, screen) {
  await page.waitForFunction(screen => document.documentElement.dataset.velokityQaScreen === screen, screen);
}

async function waitForBoard(page, level, status = "playing", moves = catalog.levels[level - 1].move_limit) {
  await page.waitForFunction(([level, status, moves]) => {
    const state = document.documentElement.dataset;
    return state.velokityQaScreen === "board" && state.velokityQaStatus === status
      && state.velokityQaLevel === String(level) && state.velokityQaMoves === String(moves)
      && state.velokityQaBusy === "false";
  }, [level, status, moves], { timeout: 30_000 });
}

async function captureLevelFlow(page, canvas) {
  const click = (x, y) => page.mouse.click(x, y);
  const capture = async name => writeFile(join(output, `${name}.png`), await canvas.screenshot());
  const saved = () => page.evaluate(() => window.velokityPortalFixture.saved());
  await click(360, 997); // Play
  await waitForScreen(page, "map");
  await capture("map");
  await click(589, 90);
  await waitForScreen(page, "settings");
  await capture("settings");
  // Drag the effects slider, then use the keyboard on the music slider.
  await page.mouse.move(629, 430);
  await page.mouse.down();
  await page.mouse.move(525, 430, { steps: 8 });
  await page.mouse.up();
  await page.waitForFunction(() => window.velokityPortalFixture.saved()?.settings.effects_volume === 50);
  await click(523, 664);
  await page.waitForFunction(() => window.velokityPortalFixture.saved()?.settings.music_volume === 50);
  await page.keyboard.press("ArrowLeft");
  await page.waitForFunction(() => window.velokityPortalFixture.saved()?.settings.music_volume === 45);
  assert.equal((await saved()).settings.effects_volume, 50);
  await click(518, 898); // Calm Mode on, then off
  await page.waitForFunction(() => window.velokityPortalFixture.saved()?.settings.calm_mode);
  assert.equal((await saved()).version, 6);
  await click(518, 898);
  await page.waitForFunction(() => window.velokityPortalFixture.saved()?.settings.calm_mode === false);
  await click(131, 90);
  await waitForScreen(page, "map");
  await click(360, 458);
  await waitForBoard(page, 1);
  await capture("level-01");

  // Preserve the existing drag between detents and the clockwise snap.
  await page.mouse.move(558, 695);
  await page.mouse.down();
  await page.mouse.move(555, 720, { steps: 4 });
  assert.equal(await page.locator("html").getAttribute("data-velokity-qa-moves"), "4");
  await page.mouse.move(535, 764, { steps: 5 });
  await waitForBoard(page, 1, "playing", 3);
  await page.mouse.up();
  await click(140, 1110); // Rewind
  await waitForBoard(page, 1);
  assert.equal((await saved()).boosters.rewind, 0);
  await click(140, 1110); // Buy Rewind from the depleted button
  await page.waitForFunction(() => window.velokityPortalFixture.saved()?.coins === 160);
  await waitForBoard(page, 1);
  await click(360, 1234); // Free booster via rewarded ad
  await page.waitForFunction(() => window.velokityPortalFixture.saved()?.booster_ad_levels["1"]);
  await waitForBoard(page, 1);
  assert.equal((await saved()).boosters.rewind, 2);

  await click(162, 695); // Gold wins level 1.
  await waitForBoard(page, 1, "won", 3);
  await capture("board-win");
  const win = await saved();
  assert.equal(win.coins, 179);
  assert.equal(win.stars, 1);
  assert.equal(win.streak, 1);
  assert.equal(win.unlocked_level, 2);
  assert.equal(win.bonus_boosters["2"].rewind, 1);
  await page.waitForFunction(() => document.documentElement.dataset.velokityQaLocked === "false");
  await click(546, 1126); // Next
  await waitForBoard(page, 2);
  await click(137, 85); // Map
  await waitForScreen(page, "map");
  assert.equal(await page.locator("html").getAttribute("data-velokity-qa-unlocked"), "2");
  await click(360, 458); // Replay level 1.
  await waitForBoard(page, 1);
  for (let move = 0; move < 4; move++) {
    await click(558, 695);
  }
  await waitForBoard(page, 1, "lost", 0);
  await capture("continue");
  assert.equal((await saved()).streak, 0);
  await click(360, 770); // Coin continue
  await waitForBoard(page, 1, "playing", 5);
  assert.equal((await saved()).coins, 119);

  // Alternate one reverse drag and one clockwise tap to spend all five moves.
  for (let move = 0; move < 5; move++) {
    if (move % 2 === 0) {
      await page.mouse.move(558, 695);
      await page.mouse.down();
      await page.mouse.move(542, 636, { steps: 3 });
      await page.mouse.up();
    } else {
      await click(558, 695);
    }
  }
  await waitForBoard(page, 1, "lost", 0);
  assert.equal(await page.locator("html").getAttribute("data-velokity-qa-continue"), "false");
  await click(360, 1126); // Retry
  await waitForBoard(page, 1);

  for (let move = 0; move < 4; move++) {
    await click(558, 695);
  }
  await waitForBoard(page, 1, "lost", 0);
  await click(360, 875); // Rewarded continue
  await waitForBoard(page, 1, "playing", 5);
  assert.equal((await saved()).coins, 119);
  const calls = await page.evaluate(() => window.velokityPortalFixture.calls);
  assert.equal(calls.filter(call => call === "rewarded:continue").length, 1);
  assert.equal(calls.filter(call => call === "interstitial").length, 4);

  await click(137, 85);
  await waitForScreen(page, "map");
  await click(131, 90);
  await waitForScreen(page, "title");
}

async function captureLaterLevels() {
  const page = await browser.newPage({ viewport: portrait, locale: "en-US", deviceScaleFactor: 1 });
  const errors = watchErrors(page);
  const canvas = page.locator("canvas");
  try {
    await page.addInitScript(() => {
      const key = "qa-portal:velokity-ring-kingdom-save-qa";
      localStorage.setItem(key, JSON.stringify({ version: 5, unlocked_level: 42 }));
    });
    await page.route("**/playgama-bridge.js", route =>
      route.fulfill({ contentType: "application/javascript", body: portalFixture }));
    for (const level of [20, 40, 60]) {
      await openGame(page, new URL(`web-qa/index.html?qa_level=${level}`, baseUrl), "title");
      await canvas.click({ position: { x: 360, y: 997 } });
      await waitForBoard(page, level);
      assert.ok(Number(await page.locator("html").getAttribute("data-velokity-qa-scroll")) > 0);
      await writeFile(join(output, `level-${level}.png`), await canvas.screenshot());
    }
    assert.deepEqual(errors, [], "Level previews logged errors or warnings");
    console.log("Verified levels 20, 40 and 60");
  } finally {
    await page.close();
  }
}

async function captureJuiceScenarios() {
  const page = await browser.newPage({ viewport: portrait, locale: "en-US", deviceScaleFactor: 1 });
  const canvas = page.locator("canvas");
  const errors = watchErrors(page);
  const scenarios = [
    { name: "combo", level: 1, pose: "surprised", combo: true },
    { name: "panic", level: 1, pose: "panic", red: 2 },
    { name: "sad", level: 1, pose: "sad", red: 4 },
    { name: "tier1", level: 1, pose: "proud", red: 3, win: true, tier: "1" },
    { name: "tier4", level: 1, pose: "celebrate", win: true, tier: "4" },
    { name: "calm", level: 1, pose: "surprised", combo: true },
  ];
  try {
    await page.addInitScript(() => {
      const scenario = new URLSearchParams(location.search).get("qa_juice");
      const key = "qa-portal:velokity-ring-kingdom-save-qa";
      localStorage.setItem(key, JSON.stringify({
        version: 5,
        streak: scenario === "tier4" ? 2 : 0,
        settings: { calm_mode: scenario === "calm" },
      }));
    });
    await page.route("**/playgama-bridge.js", route =>
      route.fulfill({ contentType: "application/javascript", body: portalFixture }));
    let normalDensity = 0;
    for (const scenario of scenarios) {
      const url = new URL(`web-qa/index.html?qa_level=${scenario.level}&qa_juice=${scenario.name}`, baseUrl);
      await openGame(page, url, "title");
      await page.mouse.click(360, 997);
      await waitForBoard(page, scenario.level);
      if (scenario.combo) {
        await page.mouse.click(162, 695); // The opening level releases both rings in a cascade.
      } else {
        for (let index = 0; index < (scenario.red ?? 0); index++) {
          await page.mouse.click(558, 695);
          const remaining = 3 - index;
          await waitForBoard(page, scenario.level, remaining === 0 ? "lost" : "playing", remaining);
        }
        if (scenario.win) {
          await page.mouse.click(162, 695);
          await waitForBoard(page, scenario.level, "won", 3 - (scenario.red ?? 0));
        }
      }
      await page.waitForFunction(name => document.documentElement.dataset.velokityQaJuice === name,
        scenario.name, { timeout: 30_000 });
      const state = await page.locator("html").evaluate(html => ({ ...html.dataset }));
      assert.equal(state.velokityQaPose, scenario.pose);
      if (scenario.combo) {
        assert.equal(state.velokityQaCombo, "2");
        const particles = Number(state.velokityQaParticles);
        assert.ok(particles > 0);
        if (scenario.name === "calm") {
          assert.equal(Number(state.velokityQaPunch), 0);
          assert.ok(particles <= 24 && particles < normalDensity);
        } else {
          normalDensity = particles;
        }
      }
      if (scenario.tier) {
        assert.equal(state.velokityQaTier, scenario.tier);
      }
      if (scenario.name === "tier4") {
        await page.waitForFunction(() => document.documentElement.dataset.velokityQaSkip === "true");
      }
      await writeFile(join(output, `juice-${scenario.name}.png`), await canvas.screenshot());
      if (scenario.name === "tier4") {
        await page.mouse.click(360, 1229);
        await page.waitForFunction(() => document.documentElement.dataset.velokityQaSkip === "false");
      }
      console.log(`Verified juice ${scenario.name}`);
    }
    assert.deepEqual(errors, [], "Juice previews logged errors or warnings");
  } finally {
    await page.close();
  }
}

async function captureMeta() {
  const page = await browser.newPage({ viewport: portrait, locale: "en-US", deviceScaleFactor: 1 });
  const canvas = page.locator("canvas");
  const errors = watchErrors(page);
  const click = (x, y) => page.mouse.click(x, y);
  const saved = () => page.evaluate(() => window.velokityPortalFixture.saved());
  const capture = async name => {
    const png = await canvas.screenshot();
    // Painted castle backgrounds make full-page PNGs larger than code-drawn screens.
    assert(png.length > 5000 && png.length <= 1_500_000, `Unexpected size for ${name}.png: ${png.length}`);
    await writeFile(join(output, `${name}.png`), png);
  };
  const attribute = (key, value) => page.waitForFunction(([key, value]) =>
    document.documentElement.dataset[key] === value, [key, value]);
  const waitForCastle = (area, built) => page.waitForFunction(([area, built]) => {
    const state = document.documentElement.dataset;
    return state.velokityQaScreen === "castle" && state.velokityQaCastle === area
      && state.velokityQaBuilt === String(built) && state.velokityQaBusy === "false";
  }, [area, built]);
  try {
    const url = new URL("web-qa/index.html", baseUrl);
    await page.route("**/playgama-bridge.js", route =>
      route.fulfill({ contentType: "application/javascript", body: portalFixture }));
    await page.addInitScript(() => {
      const key = "qa-portal:velokity-ring-kingdom-save-qa";
      if (localStorage.getItem(key) === null) {
        const bestMoves = Object.fromEntries(Array.from({ length: 15 }, (_, index) => [index + 1, 2]));
        localStorage.setItem(key, JSON.stringify({ version: 2, stars: 27, unlocked_level: 16, best_moves: bestMoves }));
      }
    });

    await openGame(page, url, "title");
    await click(360, 997);
    await waitForScreen(page, "map");
    await attribute("velokityQaCastleReady", "true");
    await click(196, 1190);
    await waitForCastle("throne_hall", 0);
    await capture("throne-hall-empty");
    await click(627, 175);
    await waitForCastle("throne_hall", 0);
    for (let built = 1; built <= 6; built++) {
      await click(360, 1187);
      if (built === 1) {
        await attribute("velokityQaPose", "happy");
      }
      await waitForCastle("throne_hall", built);
      if (built === 3) {
        const state = await saved();
        assert.equal(state.stars, 21);
        assert.equal(state.stars_earned, 27);
        assert.equal(state.stars_spent, 6);
        await capture("throne-hall-3-of-6");
      }
    }
    await attribute("velokityQaPose", "celebrate");
    await capture("castle-area-complete");
    const restored = await saved();
    assert.deepEqual(restored.castle, { throne_hall: 6 });
    assert.equal(restored.stars, 0);
    await click(627, 175);
    await waitForCastle("royal_garden", 0);
    await click(360, 1187);
    assert.deepEqual(await saved(), restored);
    await click(107, 79);
    await waitForScreen(page, "map");
    await attribute("velokityQaCastleReady", "false");

    await page.evaluate(() => {
      const clears = Array.from({ length: 45 }, (_, index) => index + 1).filter(level => level !== 5);
      const bestMoves = Object.fromEntries(clears.map(level => [level, 2]));
      window.velokityPortalFixture.seed(JSON.stringify({
        version: 5, coins: 210, stars: 44, stars_earned: 44, unlocked_level: 46, best_moves: bestMoves,
        treasures: Object.fromEntries(Array.from({ length: 8 }, (_, index) => [index + 2, true])),
      }));
    });
    await openGame(page, new URL("web-qa/index.html?qa_level=5", baseUrl), "title");
    await click(360, 997);
    await waitForBoard(page, 5);
    const milestone = catalog.levels[4];
    for (const [ring, direction] of milestone.solution) {
      const { center, radius } = milestone.rings[ring];
      const x = center[0] + 60;
      const y = center[1] + 430;
      const point = angle => [x + Math.cos(angle) * radius, y + Math.sin(angle) * radius];
      const clearance = angle => {
        const [px, py] = point(angle);
        return Math.min(...milestone.rings.filter((_, index) => index !== ring).map(other =>
          Math.abs(Math.hypot(px - other.center[0] - 60, py - other.center[1] - 430) - other.radius)));
      };
      const angle = Array.from({ length: 24 }, (_, index) => index * Math.PI / 12)
        .reduce((best, next) => clearance(next) > clearance(best) ? next : best, 0);
      if (direction === 1) {
        await click(...point(angle));
      } else {
        await page.mouse.move(...point(angle));
        await page.mouse.down();
        await page.mouse.move(...point(angle - Math.PI / 6), { steps: 5 });
        await page.mouse.up();
      }
    }
    await waitForBoard(page, 5, "won", milestone.slack);
    await attribute("velokityQaTreasure", "1");
    const rewarded = await saved();
    assert.equal(rewarded.coins, 329);
    assert.equal(rewarded.boosters.key, 2);
    assert.equal(Object.keys(rewarded.treasures).length, 9);
    await capture("win-with-treasure");

    await openGame(page, url, "title");
    await click(360, 997);
    await waitForScreen(page, "map");
    await click(523, 1190);
    await waitForScreen(page, "album");
    await attribute("velokityQaAlbumPage", "1");
    await attribute("velokityQaTreasures", "9");
    await capture("album-page-1");
    await click(587, 1160);
    await attribute("velokityQaAlbumPage", "2");
    await attribute("velokityQaTreasures", "0");
    assert.deepEqual(await saved(), rewarded);
    assert.deepEqual(errors, [], "Castle and Album logged errors or warnings");
    console.log("Verified castle, treasure rewards and album pages");
  } catch (error) {
    throw new Error(`T06 QA failed: ${errors.join("\n")}`, { cause: error });
  } finally {
    await page.close();
  }
}

async function captureShop() {
  const page = await browser.newPage({
    viewport: portrait, locale: "en-US", timezoneId: "Asia/Jakarta", deviceScaleFactor: 1,
  });
  const canvas = page.locator("canvas");
  const errors = watchErrors(page);
  const click = (x, y) => page.mouse.click(x, y);
  const saved = () => page.evaluate(() => window.velokityPortalFixture.saved());
  const state = (key, value) => page.waitForFunction(([key, value]) =>
    document.documentElement.dataset[key] === value, [key, String(value)]);
  const calls = placement => page.evaluate(placement =>
    window.velokityPortalFixture.calls.filter(call => call === `rewarded:${placement}`).length, placement);
  const capture = async name => {
    const png = await canvas.screenshot();
    assert(png.length > 5_000 && png.length <= 300_000, `Unexpected size for ${name}.png: ${png.length}`);
    await writeFile(join(output, `${name}.png`), png);
  };
  const tabs = [
    { slot: "cape", x: 145, choice: "sapphire", premium: "golden_silk", price: 1800, preview: [360, 655] },
    { slot: "crown", x: 360, choice: "silver", premium: "sun_crown", price: 2000, preview: [360, 655] },
    { slot: "fur", x: 575, choice: "lilac", premium: "golden_shaded", price: 2500, preview: [252, 765] },
  ];
  const banner = page.locator("#banner-container");
  let coins = 9000;
  try {
    await page.clock.setFixedTime(new Date("2026-11-28T16:59:00Z"));
    await page.route("**/playgama-bridge.js", route =>
      route.fulfill({ contentType: "application/javascript", body: portalFixture }));
    await page.addInitScript(() => {
      const key = "qa-portal:velokity-ring-kingdom-save-qa";
      if (localStorage.getItem(key) === null) localStorage.setItem(key, JSON.stringify({ version: 3, coins: 9000 }));
    });
    const url = new URL("web-qa/index.html", baseUrl);
    await openGame(page, url, "title");
    await click(360, 997);
    await waitForScreen(page, "map");
    await click(360, 90);
    await waitForScreen(page, "shop");
    await state("velokityQaSupport", false);
    for (const tab of tabs) {
      await click(tab.x, 201);
      await state("velokityQaShopTab", tab.slot);
      await click(...tab.preview);
      await state("velokityQaShopItem", tab.choice);
      await capture(`shop-${tab.slot}`);
    }
    assert.equal((await saved()).version, 3, "Preview never writes a save");

    for (const { slot, x, premium, price } of tabs) {
      await click(x, 201);
      await state("velokityQaShopTab", slot);
      await click(468, 765);
      await state("velokityQaShopItem", premium);
      await click(360, 875);
      await page.waitForFunction(id => window.velokityPortalFixture.saved()?.cosmetics_owned?.[id], premium);
      await state("velokityQaShopBusy", false);
      coins -= price;
      assert.equal((await saved()).coins, coins);
      await click(360, 875);
      await page.waitForFunction(([slot, id]) =>
        window.velokityPortalFixture.saved()?.cosmetics_equipped?.[slot] === id, [slot, premium]);
      await state("velokityQaShopBusy", false);
    }
    const outfit = Object.fromEntries(tabs.map(({ slot, premium }) => [slot, premium]));
    assert.deepEqual((await saved()).cosmetics_equipped, outfit);
    await capture("shop-premium-auras");
    await click(360, 875); // Remove the equipped fur.
    await page.waitForFunction(() => !window.velokityPortalFixture.saved()?.cosmetics_equipped?.fur);
    await state("velokityQaShopBusy", false);
    await click(468, 765);
    await state("velokityQaShopItem", "golden_shaded");
    await click(360, 875);
    await page.waitForFunction(() => window.velokityPortalFixture.saved()?.cosmetics_equipped?.fur === "golden_shaded");
    await state("velokityQaShopBusy", false);
    assert.equal((await saved()).coins, coins);

    await click(188, 1136); // Coin Pack stub.
    await click(520, 1136); // No Ads stub.
    assert.equal((await saved()).coins, coins);
    assert.equal((await saved()).no_ads, false);
    await page.evaluate(() => { window.velokityPortalFixture.autoRewards = false; });
    await state("velokityQaFreeLeft", 5);
    await click(510, 1022);
    await state("velokityQaShopBusy", true);
    await page.evaluate(() => window.velokityPortalFixture.rewardedState("closed"));
    await state("velokityQaShopBusy", false);
    assert.equal((await saved()).coins, coins);
    await state("velokityQaFreeLeft", 5);
    await page.evaluate(() => { window.velokityPortalFixture.autoRewards = true; });
    for (let remaining = 4; remaining >= 0; remaining--) {
      await click(510, 1022);
      await state("velokityQaFreeLeft", remaining);
      await state("velokityQaShopBusy", false);
      coins += 25;
      assert.equal((await saved()).coins, coins);
      if (remaining === 1) await capture("shop-free-coins");
    }
    await click(510, 1022);
    assert.equal(await calls("free_coins"), 6);
    assert.equal((await saved()).free_coins_date, "2026-11-28");
    await page.clock.setFixedTime(new Date("2026-11-28T17:00:00Z"));
    await state("velokityQaFreeLeft", 5);
    await click(510, 1022);
    await state("velokityQaFreeLeft", 4);
    await state("velokityQaShopBusy", false);
    coins += 25;
    assert.equal((await saved()).coins, coins);
    assert.equal((await saved()).free_coins_date, "2026-11-29");

    await click(116, 85);
    await waitForScreen(page, "map");
    await click(360, 458);
    await waitForBoard(page, 1);
    assert.equal(await banner.count(), 0);
    await page.setViewportSize({ width: 590, height: 500 });
    await state("velokityQaBanner", 0);
    assert.equal(await banner.count(), 0);
    await page.setViewportSize(landscape);
    await banner.waitFor({ state: "visible" });
    await state("velokityQaBanner", 78);
    await page.evaluate(() => {
      document.querySelector("#banner-container").style.height = "118px";
    });
    await state("velokityQaBanner", 118);
    const box = await banner.boundingBox();
    assert.equal(box.y + box.height, landscape.height);
    const scaledBottom = await page.locator("html").getAttribute("data-velokity-qa-stage-bottom");
    assert.ok(Math.abs(Number(scaledBottom) * landscape.height - box.y) < 1);
    const ratio = (landscape.height - box.height) / portrait.height;
    await click(landscape.width / 2 + (162 - 360) * ratio, 695 * ratio);
    await waitForBoard(page, 1, "won", 3);
    await banner.waitFor({ state: "detached" });
    await page.setViewportSize(portrait);
    await state("velokityQaDouble", true);
    coins += 19;
    assert.equal((await saved()).coins, coins);
    await capture("win-double-coins");

    await page.evaluate(() => { window.velokityPortalFixture.autoRewards = false; });
    await click(209, 1126);
    await state("velokityQaBusy", true);
    await page.evaluate(() => window.velokityPortalFixture.rewardedState("closed"));
    await state("velokityQaDouble", true);
    assert.equal((await saved()).coins, coins);
    await click(209, 1126);
    await state("velokityQaBusy", true);
    await page.evaluate(() => window.velokityPortalFixture.rewardedState("rewarded"));
    assert.equal((await saved()).coins, coins);
    await page.evaluate(() => window.velokityPortalFixture.rewardedState("closed"));
    await state("velokityQaDoubleClaimed", true);
    await state("velokityQaBusy", false);
    coins += 19;
    assert.equal((await saved()).coins, coins);
    await click(209, 1126);
    assert.equal(await calls("double_coins"), 2);
    assert.deepEqual((await saved()).cosmetics_equipped, outfit);

    await page.evaluate(() => {
      const fixture = window.velokityPortalFixture;
      fixture.seed(JSON.stringify({ ...fixture.saved(), no_ads: true }));
    });
    await page.setViewportSize(landscape);
    await openGame(page, new URL("web-qa/index.html?qa_level=1", baseUrl), "title");
    const scale = landscape.height / portrait.height;
    await click(landscape.width / 2, 997 * scale);
    await waitForBoard(page, 1);
    await state("velokityQaBanner", 0);
    assert.equal(await banner.count(), 0);
    assert.deepEqual(errors, [], "Monetization and shop logged errors or warnings");
    console.log("Verified cosmetics, local-day ad quota, double coins and banner clearance");
  } catch (error) {
    throw new Error(`T07 QA failed: ${errors.join("\n")}`, { cause: error });
  } finally {
    await page.close();
  }
}

async function capturePlaytest() {
  const page = await browser.newPage({ viewport: portrait, locale: "en-US", deviceScaleFactor: 1 });
  const canvas = page.locator("canvas");
  const errors = watchErrors(page);
  const click = (x, y) => page.mouse.click(x, y);
  const attr = key => page.locator("html").getAttribute(`data-velokity-qa-${key}`);
  const saved = () => page.evaluate(() => window.velokityPortalFixture.saved());
  const store = async (name, png) => {
    assert(png.length > 5_000 && png.length <= 300_000, `${name}.png has ${png.length} bytes`);
    await writeFile(join(output, `${name}.png`), png);
    return png;
  };
  const capture = async name => store(name, await canvas.screenshot());
  try {
    await page.addInitScript(() => {
      const key = "qa-portal:velokity-ring-kingdom-save-qa";
      if (localStorage.getItem(key) === null) {
        localStorage.setItem(key, JSON.stringify({ version: 5, coins: 200, unlocked_level: 21 }));
      }
      window.velokityHaptics = [];
      Object.defineProperty(navigator, "vibrate", {
        value: pattern => { window.velokityHaptics.push(pattern); return true; },
      });
    });
    await page.route("**/playgama-bridge.js", route =>
      route.fulfill({ contentType: "application/javascript", body: portalFixture }));
    await openGame(page, new URL("web-qa/index.html?qa_fur_pixels=1", baseUrl), "title");
    await click(360, 997);
    await waitForScreen(page, "map");
    const startingOffset = Number(await attr("scroll"));
    assert.ok(startingOffset > 1800);
    const x = 360 + 187 * Math.sin(20 * 0.65);
    await page.mouse.move(x, 700);
    await page.mouse.down();
    await page.mouse.move(x, 895, { steps: 12 });
    await page.mouse.up();
    await page.waitForFunction(offset =>
      Number(document.documentElement.dataset.velokityQaScroll) < offset - 150, startingOffset);
    assert.equal(await attr("screen"), "map");
    for (let index = 0; index < 30 && Number(await attr("scroll")) > 0; index++) {
      await page.mouse.wheel(0, -900);
    }
    await page.waitForFunction(() => Number(document.documentElement.dataset.velokityQaScroll) === 0);
    await capture("t07b-map-earlier-levels");

    await click(589, 91);
    await waitForScreen(page, "settings");
    await click(518, 781);
    await page.waitForFunction(() => window.velokityPortalFixture.saved()?.settings.vibration === false);
    // Bridge writes before the Godot settings button releases its save lock.
    for (let index = 0; index < 6 && !(await saved()).settings.vibration; index++) {
      await page.evaluate(() => new Promise(resolve =>
        requestAnimationFrame(() => requestAnimationFrame(resolve))));
      await click(518, 781);
    }
    await page.waitForFunction(() => window.velokityHaptics.some(pattern => pattern.length === 1 && pattern[0] === 60));
    await capture("t07b-settings");
    await click(130, 90);
    await waitForScreen(page, "map");
    await page.mouse.move(360, 700);
    // Re-entering the map focuses the current level. Scroll back to level one.
    for (let index = 0; index < 30 && Number(await attr("scroll")) > 0; index++) {
      await page.mouse.wheel(0, -900);
    }
    await page.waitForFunction(() => Number(document.documentElement.dataset.velokityQaScroll) === 0);
    await page.mouse.move(360, 458);
    await page.mouse.down();
    await page.mouse.move(365, 463);
    await page.mouse.up();
    await waitForBoard(page, 1);
    const devtools = await page.context().newCDPSession(page);
    const setDensity = async deviceScaleFactor => {
      await devtools.send("Emulation.setDeviceMetricsOverride", {
        ...portrait, deviceScaleFactor, mobile: false,
      });
      await page.waitForFunction(density =>
        document.querySelector("canvas").width === 720 * density && devicePixelRatio === density, deviceScaleFactor);
    };
    const captureZoom = async (name, rect) => {
      const { data } = await devtools.send("Page.captureScreenshot", {
        format: "png", clip: { ...rect, scale: 1 }, captureBeyondViewport: true,
      });
      const png = Buffer.from(data, "base64");
      assert.equal(png.readUInt32BE(16), rect.width * 2);
      assert.equal(png.readUInt32BE(20), rect.height * 2);
      await store(name, png);
    };
    await setDensity(2);
    await captureZoom("t07b-ring-crossing-2x", { x: 291, y: 555, width: 148, height: 120 });
    await captureZoom("t07b-ring-gap-2x", { x: 458, y: 549, width: 160, height: 176 });
    await setDensity(1);
    await devtools.detach();
    await capture("t07b-boosters-stock");
    await click(558, 695);
    await waitForBoard(page, 1, "playing", 3);
    await click(138, 1123);
    await waitForBoard(page, 1);
    assert.equal((await saved()).boosters.rewind, 0);
    await capture("t07b-boosters-empty");
    await click(138, 1123);
    await page.waitForFunction(() => window.velokityPortalFixture.saved()?.boosters.rewind === 1);
    assert.equal((await saved()).coins, 160);
    await waitForBoard(page, 1);

    await click(137, 85);
    await waitForScreen(page, "map");
    await click(360, 90);
    await waitForScreen(page, "shop");
    await click(575, 201);
    const pixelPoints = [[426, 380], [351, 341], [390, 447], [472, 508], [321, 320]];
    const samples = async png => page.evaluate(async ({ base64, pixelPoints }) => {
      const image = await createImageBitmap(await (await fetch(`data:image/png;base64,${base64}`)).blob());
      const rectangle = new OffscreenCanvas(image.width, image.height);
      const context = rectangle.getContext("2d", { willReadFrequently: true });
      context.drawImage(image, 0, 0);
      return pixelPoints.map(([x, y]) => Array.from(context.getImageData(x, y, 1, 1).data).slice(0, 3));
    }, { base64: png.toString("base64"), pixelPoints });
    await page.waitForFunction(() => document.documentElement.dataset.velokityQaShopItem === "blue_grey");
    const base = await samples(await canvas.screenshot({ scale: "css" }));
    await click(252, 765);
    await page.waitForFunction(() => document.documentElement.dataset.velokityQaShopItem === "lilac");
    const lilac = await samples(await canvas.screenshot({ scale: "css" }));
    await click(468, 765);
    await page.waitForFunction(() => document.documentElement.dataset.velokityQaShopItem === "golden_shaded");
    const golden = await samples(await capture("t07b-king-golden-shaded"));
    const delta = (a, b) => Math.max(...a.map((v, i) => Math.abs(v - b[i])));
    for (const tinted of [lilac, golden]) {
      assert.ok(delta(tinted[0], base[0]) <= 4, `Ermine changed from ${base[0]} to ${tinted[0]}`);
      assert.ok(delta(tinted[1], base[1]) <= 4, `Iris changed from ${base[1]} to ${tinted[1]}`);
      assert.ok(delta(tinted[3], base[3]) >= 12, `Paw pad did not recolor: ${tinted[3]}`);
      assert.ok(delta(tinted[4], base[4]) >= 12, `Inner ear did not recolor: ${tinted[4]}`);
    }
    const [r, g, b] = golden[2];
    const hue = 60 * (g - b) / (r - b);
    assert.ok(r > g && g > b && hue >= 30 && hue <= 45, `Golden Shaded pixel ${golden[2]} has hue ${hue}`);
    assert.deepEqual(errors, [], "Playtest fixes logged errors or warnings");
    console.log("Verified map drag and wheel, booster purchases, haptic preview and shader pixels");
  } catch (error) {
    throw new Error(`T07b QA failed: ${errors.join("\n")}`, { cause: error });
  } finally {
    await page.close();
  }
}

async function storeCampaignPng(page, name, png, allowResize = true) {
  if (allowResize && png.length > 300_000) {
    const resized = await page.evaluate(async base64 => {
      const bitmap = await createImageBitmap(await (await fetch(`data:image/png;base64,${base64}`)).blob());
      let blob;
      for (const width of [576, 504, 432, 360]) {
        const height = width * 16 / 9;
        const target = new OffscreenCanvas(width, height);
        target.getContext("2d", { alpha: false }).drawImage(bitmap, 0, 0, width, height);
        blob = await target.convertToBlob({ type: "image/png" });
        if (blob.size <= 300_000) break;
      }
      return Array.from(new Uint8Array(await blob.arrayBuffer()));
    }, png.toString("base64"));
    png = Buffer.from(resized);
  }
  assert(png.length > 5000 && png.length <= 300_000, `${name}.png has ${png.length} bytes`);
  await writeFile(join(output, `${name}.png`), png);
}

async function clickMapLevel(page, level) {
  const index = level - 1;
  const offset = Number(await page.locator("html").getAttribute("data-velokity-qa-scroll"));
  const x = 360 + 187 * Math.sin(index * 0.65);
  const y = 278 + 180 + index * 122 + Math.floor(index / 20) * 160 - offset;
  await page.mouse.click(x, y);
}

async function captureCampaign() {
  const page = await browser.newPage({ viewport: portrait, locale: "en-US", deviceScaleFactor: 1 });
  const canvas = page.locator("canvas");
  const errors = watchErrors(page);
  const stages = [
    [100], [1], [8, "gear"], [10], [16, "double_gap"], [25], [31, "chain"],
    [46, "ice"], [50], [61, "key_lock"], [75], [8, "seen"],
  ];
  const capture = async name => storeCampaignPng(page, name, await canvas.screenshot());
  const waitTip = tip => page.waitForFunction(tip =>
    document.documentElement.dataset.velokityQaTip === tip, tip);
  try {
    await page.route("**/playgama-bridge.js", route =>
      route.fulfill({ contentType: "application/javascript", body: portalFixture }));
    await page.addInitScript(() => {
      const key = "qa-portal:velokity-ring-kingdom-save-qa";
      if (localStorage.getItem(key) === null) {
        localStorage.setItem(key, JSON.stringify({ version: 5, unlocked_level: 100 }));
      }
    });
    await openGame(page, new URL("web-qa/index.html", baseUrl), "title");
    for (let index = 0; index < stages.length; index++) {
      const [level, tip] = stages[index];
      if (index === 0) {
        await page.mouse.click(360, 997);
        await waitForScreen(page, "map");
        assert.equal(await page.locator("html").getAttribute("data-velokity-qa-unlocked"), "100");
        await clickMapLevel(page, 100);
      } else {
        await page.evaluate(level => {
          const url = new URL(location.href);
          url.searchParams.set("qa_level", level);
          history.replaceState(null, "", url);
        }, level);
        await page.mouse.click(137, 85);
      }
      await waitForBoard(page, level);
      if (tip === "seen") {
        await waitTip("");
      } else if (tip) {
        await waitTip(tip);
        await capture(`t08a-tip-${tip.replaceAll("_", "-")}`);
        await page.mouse.click(360, 1026);
        await waitTip("");
        assert.equal(await page.evaluate(key => window.velokityPortalFixture.saved()?.mechanic_tips[key], tip), true);
      } else {
        await capture(`t08a-level-${String(level).padStart(3, "0")}`);
      }
    }
    assert.deepEqual(errors, [], "Campaign logged errors or warnings");
    console.log("Verified five mechanic tips and six campaign boards through level 100");
  } catch (error) {
    throw new Error(`T08a QA failed: ${errors.join("\n")}`, { cause: error });
  } finally {
    await page.close();
  }
}

async function captureExpandedCampaign() {
  const page = await browser.newPage({ viewport: portrait, locale: "id-ID", deviceScaleFactor: 1 });
  const canvas = page.locator("canvas");
  const errors = watchErrors(page);
  const click = (x, y) => page.mouse.click(x, y);
  const waitForAttribute = (key, value) => page.waitForFunction(([key, value]) =>
    document.documentElement.dataset[key] === value, [key, value]);
  const capture = async name => storeCampaignPng(page, `t08b-${name}`, await canvas.screenshot());
  const routeTo = level => page.evaluate(level => {
    const url = new URL(location.href);
    url.searchParams.set("qa_level", level);
    history.replaceState(null, "", url);
  }, level);
  const tapRing = async (board, ringId, angle) => {
    const { center: [x, y], radius } = board.rings[ringId];
    await click(60 + x + Math.cos(angle) * radius, 430 + y + Math.sin(angle) * radius);
  };
  const waitForEffects = (...kinds) => page.waitForFunction(kinds => {
    const effects = document.documentElement.dataset.velokityQaMechanicEffects?.split(",");
    return kinds.every(kind => effects?.includes(kind));
  }, kinds);
  try {
    await page.route("**/playgama-bridge.js", route =>
      route.fulfill({ contentType: "application/javascript", body: portalFixture }));
    await page.addInitScript(() => {
      const key = "qa-portal:velokity-ring-kingdom-save-qa";
      if (localStorage.getItem(key) === null) {
        localStorage.setItem(key, JSON.stringify({
          version: 6, unlocked_level: 121, settings: { language: "id" },
          treasures: Object.fromEntries(Array.from({ length: 60 }, (_, index) => [index + 1, true])),
        }));
      }
    });
    const url = new URL("web-qa/index.html", baseUrl);
    await openGame(page, url, "title");
    await click(360, 997);
    await waitForScreen(page, "map");
    await waitForAttribute("velokityQaUnlocked", "121");
    await capture("map-chapter");
    // Level 120 is a real map node, just above the header for Chapter 7.
    await clickMapLevel(page, 120);
    await waitForBoard(page, 120);
    await waitForAttribute("velokityQaHard", "Sulit");
    await capture("hard-level");

    await routeTo(175);
    await click(137, 85);
    await waitForBoard(page, 175);
    const iceBoard = catalog.levels[174];
    const frozen = iceBoard.rings.findIndex(ring => ring.ice);
    assert.ok(iceBoard.gear_links.some(link => link.includes(frozen)));
    await capture("ice-gear");
    await tapRing(iceBoard, frozen, Math.PI / 2);
    await waitForBoard(page, 175, "playing", iceBoard.move_limit - 1);
    await waitForEffects("ice");

    await routeTo(115);
    await click(137, 85);
    await waitForBoard(page, 115);
    const chainBoard = catalog.levels[114];
    assert.equal(chainBoard.rings[2].lock, 0);
    assert.deepEqual(chainBoard.rings[5].chain, [0]);
    const devtools = await page.context().newCDPSession(page);
    await devtools.send("Emulation.setDeviceMetricsOverride", { ...portrait, deviceScaleFactor: 2, mobile: false });
    await page.waitForFunction(() => document.querySelector("canvas").width === 1440);
    const clip = { x: 151, y: 588, width: 420, height: 236, scale: 1 };
    const { data } = await devtools.send("Page.captureScreenshot", { format: "png", clip });
    const zoom = Buffer.from(data, "base64");
    assert.equal(zoom.readUInt32BE(16), clip.width * 2);
    assert.equal(zoom.readUInt32BE(20), clip.height * 2);
    await storeCampaignPng(page, "t08b-chain-lock-2x", zoom, false);
    await devtools.send("Emulation.setDeviceMetricsOverride", { ...portrait, deviceScaleFactor: 1, mobile: false });
    await page.waitForFunction(() => {
      const canvas = document.querySelector("canvas");
      return canvas.width === 720 && canvas.height === 1280 && devicePixelRatio === 1;
    });
    for (let step = 1; step <= 3; step++) {
      await tapRing(chainBoard, 0, Math.PI / 2);
      await waitForBoard(page, 115, "playing", chainBoard.move_limit - step);
    }
    await waitForEffects("chain", "lock");

    await routeTo(150);
    await click(137, 85);
    await waitForBoard(page, 150);
    await capture("level-150");

    await page.evaluate(() => {
      const saved = window.velokityPortalFixture.saved();
      window.velokityPortalFixture.seed(JSON.stringify({ ...saved, unlocked_level: 300 }));
    });
    await openGame(page, url, "title");
    await click(360, 997);
    await waitForScreen(page, "map");
    await waitForAttribute("velokityQaUnlocked", "300");
    await clickMapLevel(page, 300);
    await waitForBoard(page, 300);
    await capture("level-300");
    await click(137, 85);
    await waitForScreen(page, "map");
    await click(523, 1190);
    await waitForScreen(page, "album");
    for (let number = 2; number <= 7; number++) {
      await click(587, 1160);
      await waitForAttribute("velokityQaAlbumPage", String(number));
    }
    await waitForAttribute("velokityQaTreasures", "6");
    await capture("album-page-7");
    assert.deepEqual(errors, [], "Expanded campaign logged errors or warnings");
    console.log("Verified campaign through level 300, mechanic effects, Hard label and Album page seven");
  } catch (error) {
    const state = await page.locator("html").evaluate(html => ({ ...html.dataset }));
    throw new Error(`T08b QA failed at ${state.velokityQaScreen} / level ${state.velokityQaLevel}`
      + ` / ${state.velokityQaStatus} / moves ${state.velokityQaMoves}: ${errors.join("\n")}`, { cause: error });
  } finally {
    await page.close();
  }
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
    await waitForScreen(page, "map");
    await canvas.tap({ position: { x: 180, y: 229 } });
    await waitForBoard(page, 1);
    // Touch 23 CSS px inside the visible ring's centerline.
    await canvas.tap({ position: { x: 256, y: 348 } });
    await waitForBoard(page, 1, "playing", 3);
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
    if (qa && bridge === "fixture") {
      await page.addInitScript(() => {
        const key = "qa-portal:velokity-ring-kingdom-save-qa";
        if (localStorage.getItem(key) === null) {
          localStorage.setItem(key, JSON.stringify({ version: 1, coins: 200 }));
        }
      });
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
      await captureLevelFlow(page, canvas);
      // The fixture supplies English despite the device locale, then stores the user's choice.
      await canvas.click({ position: { x: 234, y: 1128 } });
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
  await captureLaterLevels();
  await captureJuiceScenarios();
  await captureMeta();
  await captureShop();
  await capturePlaytest();
  await captureCampaign();
  await captureExpandedCampaign();
} finally {
  await browser.close();
}
