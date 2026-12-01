// Browser smoke test for the Web export (headless Chromium via Playwright).
//   python3 -m http.server 8060 --directory builds/web &
//   node tests/web_smoke.js http://localhost:8060/index.html /tmp/shots
// Checks: loads to the title screen with no console errors; integer scaling with black bars;
// keyboard New Game -> lobby; with touch emulated (iPad landscape) the touch controls appear and
// the D-pad moves Inky; in portrait the "rotate your iPad" note shows.
// The game publishes window.unwritten = {scene, busy, inky, touch, dialogue} on web builds.
const { chromium } = require('playwright');

const url = process.argv[2] || 'http://localhost:8060/index.html';
const out = process.argv[3] || '.';
let fails = 0;
const check = (ok, what) => { console.log((ok ? 'PASS  ' : 'FAIL  ') + what); if (!ok) fails++; };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function open(browser, opts) {
  const ctx = await browser.newContext(opts);
  const page = await ctx.newPage();
  const errors = [];
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));
  await page.goto(url);
  return { ctx, page, errors };
}

async function waitScene(page, name, timeout = 60000) {
  try {
    await page.waitForFunction((n) => window.unwritten && window.unwritten.scene === n && !window.unwritten.busy, name, { timeout });
    return true;
  } catch (e) { return false; }
}

// Where a 320x240 canvas pixel lands on the page (CSS px), given integer scaling + centring.
function gameToPage(vw, vh, dpr, x, y) {
  const s = Math.floor(Math.min((vw * dpr) / 320, (vh * dpr) / 240));
  const css = s / dpr;
  const ox = (vw - 320 * css) / 2, oy = (vh - 240 * css) / 2;
  return { x: ox + (x + 0.5) * css, y: oy + (y + 0.5) * css, scale: s, ox, oy, css };
}

(async () => {
  const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });

  // 1. Desktop, keyboard.
  {
    const vw = 1180, vh = 820;
    const { ctx, page, errors } = await open(browser, { viewport: { width: vw, height: vh } });
    const ok = await waitScene(page, 'Title');
    check(ok, 'desktop: loads to the title screen');
    await sleep(1500);
    await page.screenshot({ path: `${out}/web_1_title_desktop.png` });
    const st = await page.evaluate(() => window.unwritten);
    check(st && st.touch === false, 'desktop: no touch controls without a touchscreen');
    // Integer scale, centred, black bars: check pixels just outside / inside the game area.
    const g = gameToPage(vw, vh, 1, 0, 0);
    const png = await page.screenshot();
    const { PNG } = (() => { try { return require('pngjs'); } catch (e) { return {}; } })();
    if (PNG) {
      const img = PNG.sync.read(png);
      const px = (x, y) => { const i = (img.width * y + x) * 4; return [img.data[i], img.data[i + 1], img.data[i + 2]]; };
      const left = Math.round(g.ox), top = Math.round(g.oy);
      const bars = [px(left - 2, 400), px(5, 5), px(vw - 3, vh - 3)].every((c) => c[0] + c[1] + c[2] === 0);
      check(bars, `desktop: black bars around a ${g.scale}x game area at (${left}, ${top})`);
    } else {
      console.log('(pngjs not installed: bar check skipped, see screenshot)');
    }
    await page.keyboard.press('Enter');
    check(await waitScene(page, 'Lobby', 15000), 'desktop: Enter on New Game loads the lobby');
    const x0 = (await page.evaluate(() => window.unwritten.inky))[0];
    await page.keyboard.down('d'); await sleep(700); await page.keyboard.up('d');
    const x1 = (await page.evaluate(() => window.unwritten.inky))[0];
    check(x1 - x0 > 20, `desktop: D key walks Inky (${(x1 - x0).toFixed(1)} px)`);
    await page.screenshot({ path: `${out}/web_2_lobby_desktop.png` });
    check(errors.length === 0, `desktop: no console errors${errors.length ? ': ' + errors.join(' | ') : ''}`);
    await ctx.close();
  }

  // 2. iPad landscape with touch.
  {
    const vw = 1194, vh = 834, dpr = 2;
    const { ctx, page, errors } = await open(browser, { viewport: { width: vw, height: vh }, deviceScaleFactor: dpr, hasTouch: true, isMobile: true });
    check(await waitScene(page, 'Title'), 'iPad landscape: loads to the title screen');
    await sleep(1000);
    await page.screenshot({ path: `${out}/web_3_title_ipad.png` });
    const rotateShown = await page.evaluate(() => getComputedStyle(document.getElementById('rotate-note')).display !== 'none');
    check(!rotateShown, 'iPad landscape: no rotate note');
    const ng = gameToPage(vw, vh, dpr, 231, 156);   // New Game row
    console.log(`  game scale ${ng.scale}x device px, area ${320 * ng.css}x${240 * ng.css} CSS px at (${ng.ox}, ${ng.oy})`);
    await page.touchscreen.tap(ng.x, ng.y);
    check(await waitScene(page, 'Lobby', 15000), 'iPad: tapping New Game loads the lobby');
    await sleep(300);
    const st = await page.evaluate(() => window.unwritten);
    check(st.touch === true, 'iPad: touch controls show in the lobby');
    await page.screenshot({ path: `${out}/web_4_lobby_touch_ipad.png` });
    // Hold the D-pad's right arm with a raw touch (CDP) for 0.7 s.
    const cdp = await ctx.newCDPSession(page);
    const r = gameToPage(vw, vh, dpr, 58, 206);
    const x0 = st.inky[0];
    await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: r.x, y: r.y, id: 1 }] });
    await sleep(700);
    await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    await sleep(200);
    const x1 = (await page.evaluate(() => window.unwritten.inky))[0];
    check(x1 - x0 > 20, `iPad: holding the D-pad walks Inky right (${(x1 - x0).toFixed(1)} px)`);
    check(errors.length === 0, `iPad: no console errors${errors.length ? ': ' + errors.join(' | ') : ''}`);
    await ctx.close();
  }

  // 3. iPad portrait: rotate note.
  {
    const { ctx, page } = await open(browser, { viewport: { width: 834, height: 1194 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true });
    await sleep(3000);
    const shown = await page.evaluate(() => { const d = document.getElementById('rotate-note'); return d && getComputedStyle(d).display !== 'none'; });
    check(shown, 'iPad portrait: "rotate your iPad" note shows');
    await page.screenshot({ path: `${out}/web_5_portrait_ipad.png` });
    await ctx.close();
  }

  await browser.close();
  console.log(`=== WEB SMOKE DONE: ${fails} failed ===`);
  process.exit(fails ? 1 : 0);
})();
