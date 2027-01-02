import { chromium } from 'playwright'; import { withCSP } from './csp.mjs';
const base = process.argv[2]; const browser = await chromium.launch();
for (const width of [320, 768, 1440]) {
  const ctx = await browser.newContext({ viewport: { width, height: 700 } }); await withCSP(ctx);
  const page = await ctx.newPage(); await page.goto(base + '/packages/p256k/', { waitUntil: 'load' });
  const r = await page.evaluate(() => [...document.querySelectorAll('pre')].filter(p => p.offsetParent).map(pre => {
    const panel = pre.closest('[class*="bg-["]') || pre.parentElement.parentElement; const b = pre.getBoundingClientRect(); const pb = panel.getBoundingClientRect();
    const btn = panel.querySelector('button[data-copy-text]') || panel.querySelector('button'); const bb = btn ? btn.getBoundingClientRect() : null;
    const longest = Math.max(...[...pre.querySelectorAll('p, .block, code > span')].map(l => l.scrollWidth), 0);
    return { preClient: pre.clientWidth, preScroll: pre.scrollWidth, preOverflowX: getComputedStyle(pre).overflowX, panelLeft: Math.round(pb.left), panelRight: Math.round(pb.right), panelOverflow: getComputedStyle(panel).overflowX, buttonRight: bb ? Math.round(bb.right) : null, viewport: innerWidth, pInPre: pre.querySelectorAll('p').length, tabindex: pre.getAttribute('tabindex'), longestLine: longest };
  }));
  console.log(width, JSON.stringify(r));
  await ctx.close();
}
await browser.close();
