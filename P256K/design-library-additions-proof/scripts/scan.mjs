// Headless accessibility + layout scan. Usage: node scan.mjs <base-url> <out.json> <shots-dir> <path1,path2,...>
import { chromium } from 'playwright'; import { AxeBuilder } from '@axe-core/playwright'; import fs from 'node:fs'; import { withCSP } from './csp.mjs';
const [base, out, shots, pathsArg] = process.argv.slice(2);
const paths = pathsArg.split(','); const widths = [320, 768, 1024, 1440]; const schemes = ['light', 'dark'];
fs.mkdirSync(shots, { recursive: true });
const browser = await chromium.launch(); const results = { base, axe: [], overflow: [], console: [] };
for (const scheme of schemes) for (const width of widths) {
  const ctx = await browser.newContext({ viewport: { width, height: 900 }, colorScheme: scheme }); await withCSP(ctx);
  for (const p of paths) {
    const page = await ctx.newPage(); const msgs = [];
    page.on('console', m => { if (m.type() === 'error') msgs.push(m.text().slice(0, 160)); });
    await page.goto(base + p, { waitUntil: 'load' });
    const axe = await new AxeBuilder({ page }).withTags(['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa', 'wcag22aa', 'best-practice']).analyze();
    for (const v of axe.violations) results.axe.push({ page: p, width, scheme, id: v.id, impact: v.impact, tags: v.tags.filter(t => /^wcag\d{3,4}$/.test(t)), nodes: v.nodes.length, sample: v.nodes.slice(0, 3).map(n => ({ target: n.target.join(' '), html: n.html.slice(0, 110), msg: (n.any[0]?.message || n.all[0]?.message || n.none[0]?.message || '').slice(0, 150) })) });
    const ov = await page.evaluate(() => ({ sw: document.documentElement.scrollWidth, iw: window.innerWidth }));
    if (ov.sw > ov.iw) results.overflow.push({ page: p, width, scheme, ...ov });
    if (msgs.length) results.console.push({ page: p, width, scheme, msgs });
    const name = (p.replace(/\W+/g, '_') || 'home') + `_${width}_${scheme}.png`;
    await page.screenshot({ path: `${shots}/${name}`, fullPage: true });
    await page.close();
  }
  await ctx.close();
}
await browser.close(); fs.writeFileSync(out, JSON.stringify(results, null, 1));
// summary
const byRule = {}; for (const a of results.axe) { const k = `${a.id} [${a.impact}] ${a.tags.join(',')}`; byRule[k] ??= { pages: new Set(), combos: 0, nodesMax: 0, light: 0, dark: 0 }; byRule[k].pages.add(a.page); byRule[k].combos++; byRule[k].nodesMax = Math.max(byRule[k].nodesMax, a.nodes); byRule[k][a.scheme] += a.nodes; }
console.log('axe-core', (await import('axe-core')).default.version, '| combos scanned:', paths.length * widths.length * schemes.length);
for (const [k, v] of Object.entries(byRule)) console.log(`${k} | pages ${v.pages.size}/${paths.length} | page×width×scheme hits ${v.combos} | max nodes on one page ${v.nodesMax} | node hits light ${v.light} dark ${v.dark}`);
console.log('horizontal overflow:', JSON.stringify(results.overflow)); console.log('console errors:', JSON.stringify(results.console.slice(0, 3)));
