// Motion under the reduced-motion setting. Usage: node motion.mjs <base-url> [paths,comma,separated]
// Counts elements whose computed transition or animation lasts longer than 1 ms, with the
// setting off and on, and lists which properties they animate.
import { chromium } from 'playwright'; import { withCSP } from './csp.mjs';
const base = process.argv[2];
const paths = (process.argv[3] || '/,/packages/,/packages/p256k/,/blog/,/blog/hello-world/,/404.html,/blog/404.html,/packages/404.html').split(',');
const browser = await chromium.launch();
for (const reducedMotion of ['no-preference', 'reduce']) {
  const ctx = await browser.newContext({ viewport: { width: 1440, height: 900 }, reducedMotion }); await withCSP(ctx);
  let total = 0, moving = 0; const props = {};
  for (const p of paths) {
    const page = await ctx.newPage(); await page.goto(base + p, { waitUntil: 'load' });
    const r = await page.evaluate(() => {
      const secs = v => Math.max(...v.split(',').map(s => s.trim().endsWith('ms') ? parseFloat(s) / 1000 : parseFloat(s)));
      const els = [...document.querySelectorAll('body *')]; let n = 0; const props = {};
      for (const el of els) for (const pseudo of [null, '::before', '::after']) {
        const cs = getComputedStyle(el, pseudo);
        const t = secs(cs.transitionDuration), a = cs.animationName !== 'none' ? secs(cs.animationDuration) : 0;
        if (t > 0.001 || a > 0.001) { if (!pseudo) n++; const k = (a > 0.001 ? 'animation ' + cs.animationName : cs.transitionProperty.replace(/, /g, ',').split(',').slice(0, 3).join(',') + (cs.transitionProperty.split(',').length > 3 ? ',…' : '')) + ' ' + cs.transitionDuration.split(',')[0]; props[k] = (props[k] || 0) + 1; }
      }
      return { els: els.length, n, props };
    });
    total += r.els; moving += r.n; for (const [k, v] of Object.entries(r.props)) props[k] = (props[k] || 0) + v;
    if (p === '/packages/p256k/') console.log(`  ${reducedMotion} ${p}: ${r.n} of ${r.els} elements`);
    await page.close();
  }
  console.log(`prefers-reduced-motion: ${reducedMotion} | ${moving} of ${total} elements on ${paths.length} pages still transition or animate`);
  for (const [k, v] of Object.entries(props).sort((a, b) => b[1] - a[1])) console.log(`    ${v} × ${k}`);
  await ctx.close();
}
await browser.close();
