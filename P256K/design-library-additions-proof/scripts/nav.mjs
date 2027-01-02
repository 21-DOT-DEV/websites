// Keyboard, accessibility tree, cost and contrast checks for NavigationMenu. Usage: node nav.mjs <proof-base> <baseline-base>
import { chromium } from 'playwright'; import { AxeBuilder } from '@axe-core/playwright';
const [base, baseline] = process.argv.slice(2); const browser = await chromium.launch();
const lum = c => { const [r, g, b] = c.map(v => { v /= 255; return v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4; }); return 0.2126 * r + 0.7152 * g + 0.0722 * b; };
const ratio = (a, b) => { const [x, y] = [lum(a), lum(b)].sort((p, q) => q - p); return ((x + 0.05) / (y + 0.05)).toFixed(2); };
const rgb = s => s.match(/[\d.]+/g).slice(0, 3).map(Number);
for (const width of [320, 768, 1024, 1440]) for (const scheme of ['light', 'dark']) {
  const ctx = await browser.newContext({ viewport: { width, height: 800 }, colorScheme: scheme, reducedMotion: scheme === 'dark' ? 'reduce' : 'no-preference' }); const page = await ctx.newPage(); await page.goto(base + '/packages/p256k/');
  const st = await page.evaluate(() => { const d = document.querySelector('nav details'), ul = document.querySelector('nav > ul'); const v = e => getComputedStyle(e).display !== 'none'; const s = d.querySelector('summary').getBoundingClientRect();
    return { disclosureShown: v(d), listShown: v(ul), summary: Math.round(s.width) + 'x' + Math.round(s.height), overflow: document.querySelector('header').scrollWidth > innerWidth, cur: [...document.querySelectorAll('nav [aria-current]')].filter(e => e.offsetParent).map(e => e.textContent + ':' + getComputedStyle(e).fontWeight + ':' + getComputedStyle(e).textDecorationLine) }; });
  const axe = await new AxeBuilder({ page }).include('header').withTags(['wcag2a', 'wcag2aa', 'wcag21aa', 'wcag22aa']).analyze();
  console.log(`${width}px ${scheme}${scheme === 'dark' ? '+reduced-motion' : ''}: disclosure=${st.disclosureShown} list=${st.listShown} summary=${st.summary} headerOverflow=${st.overflow} current=${JSON.stringify(st.cur)} axe(header) violations=${axe.violations.length} ${axe.violations.map(v => v.id)}`);
  await ctx.close(); }
// keyboard walk at 320
{ const ctx = await browser.newContext({ viewport: { width: 320, height: 800 } }); const page = await ctx.newPage(); await page.goto(base + '/packages/p256k/'); const log = [];
  const cur = () => page.evaluate(() => { const e = document.activeElement, cs = getComputedStyle(e), r = e.getBoundingClientRect(); return `${e.tagName.toLowerCase()} "${e.innerText.trim()}" outline=${cs.outlineStyle} ${cs.outlineWidth} ${cs.outlineColor} ${Math.round(r.width)}x${Math.round(r.height)}`; });
  await page.keyboard.press('Tab'); log.push('Tab → ' + await cur()); await page.keyboard.press('Tab'); log.push('Tab → ' + await cur());
  log.push('open before Enter: ' + await page.evaluate(() => document.querySelector('nav details').open)); await page.keyboard.press('Enter'); log.push('open after Enter: ' + await page.evaluate(() => document.querySelector('nav details').open));
  for (let i = 0; i < 3; i++) { await page.keyboard.press('Tab'); log.push('Tab → ' + await cur()); }
  await page.keyboard.press('Escape'); log.push('open after Escape: ' + await page.evaluate(() => document.querySelector('nav details').open));
  await page.keyboard.press('Shift+Tab'); await page.keyboard.press('Shift+Tab'); await page.keyboard.press('Shift+Tab'); log.push('Shift+Tab ×3 → ' + await cur()); await page.keyboard.press('Space'); log.push('open after Space on summary: ' + await page.evaluate(() => document.querySelector('nav details').open));
  console.log('\n== keyboard @320px\n  ' + log.join('\n  '));
  console.log('== accessibility tree of the header, closed:\n' + (await page.locator('header').ariaSnapshot()).split('\n').map(l => '    ' + l).join('\n'));
  await page.locator('nav summary').click(); console.log('== accessibility tree of nav, open:\n' + (await page.locator('header nav').ariaSnapshot()).split('\n').map(l => '    ' + l).join('\n'));
  const panel = await page.evaluate(() => { const ul = document.querySelector('nav details ul'), r = ul.getBoundingClientRect(), h = document.querySelector('header').getBoundingClientRect(); return { left: r.left, right: Math.round(r.right), top: Math.round(r.top), headerBottom: Math.round(h.bottom), links: [...ul.querySelectorAll('a')].map(a => Math.round(a.getBoundingClientRect().width) + 'x' + Math.round(a.getBoundingClientRect().height)) }; }); console.log('== open panel geometry @320:', JSON.stringify(panel));
  await page.screenshot({ path: '/tmp/dla/shots-proof/nav_open_320.png' });
  // toggle cost: time from click to next frame, 30 runs
  const t = await page.evaluate(async () => { const s = document.querySelector('nav summary'); const out = []; for (let i = 0; i < 30; i++) { const t0 = performance.now(); s.click(); await new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r))); out.push(performance.now() - t0); } out.sort((a, b) => a - b); return { median: out[15].toFixed(1), p95: out[28].toFixed(1) }; }); console.log('== toggle click → 2 frames later, 30 runs (ms):', JSON.stringify(t), '| scripts on page:', await page.evaluate(() => document.querySelectorAll('script:not([type="application/ld+json"])').length));
  await ctx.close(); }
// colour pairs used by the three parts, measured from computed styles
{ const ctx = await browser.newContext({ viewport: { width: 1440, height: 800 } }); const page = await ctx.newPage(); await page.goto(base + '/packages/p256k/');
  const c = await page.evaluate(() => { const a = document.querySelector('nav > ul a:not([aria-current])'), cur = document.querySelector('nav > ul a[aria-current]'); const g = e => getComputedStyle(e).color; return { link: g(a), current: g(cur) }; });
  await page.hover('nav > ul a:not([aria-current])'); await page.waitForTimeout(400); const hover = await page.evaluate(() => getComputedStyle(document.querySelector('nav > ul a:not([aria-current])')).color);
  const white = [255, 255, 255]; console.log('\n== text pairs: link gray-700 on white', ratio(rgb(c.link), white), '| current gray-900 on white', ratio(rgb(c.current), white), '| hover', hover, 'on white', ratio(rgb(hover), white));
  const ring = [37, 99, 235]; const surfaces = { 'white (header, page)': [255, 255, 255], 'gray-50 (hero, cards)': [249, 250, 251], 'orange-50 (help band)': [255, 247, 237], 'gray-900 (footer)': [17, 24, 39], '#1c1e28 (code panel)': [28, 30, 40], 'gray-100': [243, 244, 246], 'gray-800 (dark card)': [31, 41, 55] };
  console.log('== focus ring blue-600 #2563eb against each surface (needs 3:1, WCAG 1.4.11):', Object.entries(surfaces).map(([k, v]) => `${k} ${ratio(ring, v)}`).join(' | ')); await ctx.close(); }
// bytes
{ const sizes = {}; for (const [name, b] of [['baseline', baseline], ['proof', base]]) { sizes[name] = {}; for (const p of ['/', '/packages/p256k/', '/404.html', '/static/style.css']) { const r = await fetch(b + p); const buf = Buffer.from(await r.arrayBuffer()); const zlib = await import('node:zlib'); sizes[name][p] = [buf.length, zlib.gzipSync(buf, { level: 9 }).length, zlib.brotliCompressSync(buf).length]; } }
  console.log('\n== bytes raw/gzip/brotli'); for (const p of Object.keys(sizes.baseline)) console.log(`  ${p}: baseline ${sizes.baseline[p].join('/')} → proof ${sizes.proof[p].join('/')} (Δ ${sizes.proof[p].map((v, i) => (v - sizes.baseline[p][i] >= 0 ? '+' : '') + (v - sizes.baseline[p][i])).join('/')})`); }
await browser.close();
