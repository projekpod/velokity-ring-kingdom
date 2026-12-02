import assert from "node:assert/strict";
import { chromium } from "playwright";

export const qaScreen = "data-velokity-qa-screen";

export function launch() {
  return chromium.launch({
    channel: "chromium",
    executablePath: process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH,
    headless: true,
    args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader"],
  });
}

export function watchErrors(page) {
  const errors = [];
  page.on("pageerror", error => errors.push(error.message));
  page.on("console", message => {
    if (["error", "warning"].includes(message.type())) errors.push(message.text());
  });
  return errors;
}

export async function openGame(page, url, route = null) {
  const [response] = await Promise.all([
    page.goto(String(url)),
    page.waitForEvent("console", {
      predicate: message => message.text().includes("WebGL 2.0"),
      timeout: 30_000,
    }),
  ]);
  assert(response?.ok(), `Could not load ${url}`);
  await page.locator("#status").waitFor({ state: "detached", timeout: 30_000 });
  if (route !== null) {
    await page.waitForFunction(
      ([name, value]) => document.documentElement.getAttribute(name) === value,
      [qaScreen, route],
    );
  }
  await page.evaluate(() => new Promise(resolve => {
    requestAnimationFrame(() => requestAnimationFrame(resolve));
  }));
  assert.equal(await page.locator("html").getAttribute(qaScreen), route);
}

export function fixedDate(page) {
  return page.clock.setFixedTime(new Date("2026-11-25T05:00:00Z"));
}

export function ringDragPath(board, ringId, direction, {
  angle, scale = 1, left = 0, top = 0, detents = 1.07,
} = {}) {
  const ring = board.rings[ringId];
  const [x, y] = ring.center;
  const designScale = board.board_scale ?? 1;
  const point = angle => [x + Math.cos(angle) * ring.radius, y + Math.sin(angle) * ring.radius];
  const clearance = angle => {
    const [px, py] = point(angle);
    return Math.min(...board.rings.filter((_, index) => index !== ringId).map(other =>
      Math.abs(Math.hypot(px - other.center[0], py - other.center[1]) - other.radius)));
  };
  angle ??= Array.from({ length: 48 }, (_, index) => index * Math.PI / 24)
    .reduce((best, next) => clearance(next) > clearance(best) ? next : best, 0);
  const segments = 3;
  return Array.from({ length: segments + 1 }, (_, index) => {
    const [px, py] = point(angle + direction * index / segments * Math.PI / 6 * detents);
    return [left + (60 + px / designScale) * scale, top + (430 + py / designScale) * scale];
  });
}

export async function dragRing(page, board, ringId, direction, options = {}) {
  const [start, ...points] = ringDragPath(board, ringId, direction, options);
  await page.mouse.move(...start);
  await page.mouse.down();
  for (const point of points) await page.mouse.move(...point);
  if (!options.hold) await page.mouse.up();
}


export async function captureCanvas(page, canvas, options) {
  const clip = await canvas.boundingBox();
  assert(clip, "Canvas is visible");
  return page.screenshot({ ...options, clip });
}
