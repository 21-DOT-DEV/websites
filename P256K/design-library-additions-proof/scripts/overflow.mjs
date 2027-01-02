// Which elements make a page wider than the screen? Usage: node overflow.mjs <base-url> <width> [paths]
import { chromium } from 'playwright'; import { withCSP } from './csp.mjs';
const base = process.argv[2]; const width = +(process.argv[3] || 320);
const paths = (process.argv[4] || '/,/packages/,/packages/p256k/,/blog/,/blog/hello-world/,/404.html,/blog/404.html,/packages/404.html').split(',');
const browser = await chromium.launch(); const ctx = await browser.newContext({ viewport: { width, height: 700 } }); await withCSP(ctx);
for (const p of paths) {
  const page = await ctx.newPage(); await page.goto(base + p, { waitUntil: 'load' });
  const r = await page.evaluate(() => {
    const vw = document.documentElement.clientWidth; const out = [];
    for (const el of document.querySelectorAll('body *')) {
      const b = el.getBoundingClientRect(); if (b.width === 0) continue;
      if (b.right > vw + 0.5) { let clipped = false; for (let a = el.parentElement; a && a !== document.body; a = a.parentElement) { const o = getComputedStyle(a).overflowX; if (o !== 'visible') { clipped = true; break; } }
        if (!clipped) out.push({ tag: el.tagName.toLowerCase(), cls: (el.getAttribute('class') || '').slice(0, 60), right: Math.round(b.right), w: Math.round(b.width), text: (el.textContent || '').trim().slice(0, 30) }); }
    }
    return { doc: document.documentElement.scrollWidth, vw, offenders: out.length, first: out.slice(0, 6) };
  });
  console.log(`${p} at ${width}px: document ${r.doc}px wide, viewport ${r.vw}px, ${r.offenders} elements past the right edge`);
  for (const o of r.first) console.log('   ', JSON.stringify(o));
  await page.close();
}
await browser.close();
