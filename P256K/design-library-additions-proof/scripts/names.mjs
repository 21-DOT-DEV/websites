// Accessible names of new-tab links and the breadcrumb, from Chromium's accessibility tree.
// Usage: node names.mjs <base-url>
import { chromium } from 'playwright'; import { withCSP } from './csp.mjs';
const base = process.argv[2]; const browser = await chromium.launch();
const ctx = await browser.newContext({ viewport: { width: 1440, height: 900 } }); await withCSP(ctx);
let total = 0, withHint = 0, withRel = 0;
for (const p of ['/', '/packages/', '/packages/p256k/', '/blog/', '/blog/hello-world/', '/404.html', '/blog/404.html', '/packages/404.html']) {
  const page = await ctx.newPage(); await page.goto(base + p, { waitUntil: 'load' });
  const rows = await page.evaluate(() => [...document.querySelectorAll('a[target=_blank]')].map(a => ({ rel: a.rel, id: a.dataset.x = String(Math.random()) })));
  const names = [];
  for (const a of await page.locator('a[target=_blank]').all()) { const snap = await a.ariaSnapshot(); names.push(snap.split('\n')[0]); }
  total += rows.length; withRel += rows.filter(r => /noopener/.test(r.rel)).length; withHint += names.filter(n => /opens in a new tab/.test(n)).length;
  if (p === '/packages/') { console.log('new-tab links on /packages/:'); for (const n of [...new Set(names)]) console.log('   ', n.slice(0, 110)); }
  if (p === '/packages/p256k/') {
    const cdp = await ctx.newCDPSession(page); const { nodes } = await cdp.send('Accessibility.getFullAXTree');
    console.log('landmarks on /packages/p256k/:', JSON.stringify(nodes.filter(n => ['navigation', 'banner', 'main', 'contentinfo'].includes(n.role?.value)).map(n => `${n.role.value}${n.name?.value ? ' "' + n.name.value + '"' : ''}`)));
    console.log('breadcrumb:', (await page.locator('nav[aria-label=Breadcrumb]').ariaSnapshot()).replace(/\n\s*/g, ' | '));
    for (const w of [320, 1440]) { await page.setViewportSize({ width: w, height: 800 }); const t = await page.evaluate(() => [...document.querySelectorAll('nav[aria-label=Breadcrumb] a')].map(a => { const b = a.getBoundingClientRect(); return `${Math.round(b.width)}x${Math.round(b.height)}`; })); const nav = await page.evaluate(() => { const b = document.querySelector('nav[aria-label=Breadcrumb]').getBoundingClientRect(); return [Math.round(b.left), Math.round(b.top), Math.round(b.width), Math.round(b.height)]; }); console.log(`breadcrumb link targets at ${w}px:`, t.join(', '), '| nav box', JSON.stringify(nav)); }
  }
  await page.close();
}
console.log(`new-tab links on 8 pages: ${total} | with rel=noopener: ${withRel} | whose accessible name ends with the hint: ${withHint}`);
await browser.close();
