// Browser check of every proposed colour pair, plus the skip link. Usage: node swatch.mjs <swatch-dir> <proof-base>
import { chromium } from 'playwright'; import { AxeBuilder } from '@axe-core/playwright';
const [dir, base] = process.argv.slice(2); const browser = await chromium.launch(); const c0 = await browser.newContext(); const page = await c0.newPage(); await page.goto('file://' + dir + '/index.html');
const rows = await page.evaluate(() => { const lum = c => { const [r, g, b] = c.match(/[\d.]+/g).slice(0, 3).map(v => { v /= 255; return v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4; }); return 0.2126 * r + 0.7152 * g + 0.0722 * b; };
  return [...document.querySelectorAll('[data-pair]')].map(e => { const cs = getComputedStyle(e); const [x, y] = [lum(cs.color), lum(cs.backgroundColor)].sort((a, b) => b - a); return { pair: e.dataset.pair, text: e.textContent, measured: ((x + 0.05) / (y + 0.05)).toFixed(2), expect: e.dataset.expect }; }); });
const axe = await new AxeBuilder({ page }).withRules(['color-contrast']).analyze();
console.log('pairs:', rows.length, '| min measured:', Math.min(...rows.map(r => +r.measured)), '| below 4.5:', rows.filter(r => +r.measured < 4.5).length, '| Swift value ≠ browser value:', rows.filter(r => r.measured !== r.expect).length, '| axe color-contrast violations:', axe.violations.reduce((a, v) => a + v.nodes.length, 0), 'passes:', axe.passes.reduce((a, v) => a + v.nodes.length, 0));
for (const r of rows) console.log(`  ${r.pair}: ${r.text} = ${r.measured}`);
// skip link
const ctx = await browser.newContext({ viewport: { width: 320, height: 800 } }); const p = await ctx.newPage(); await p.goto(base + '/packages/p256k/');
const before = await p.evaluate(() => { const a = document.querySelector('a[href="#main"]'); const r = a.getBoundingClientRect(); return `${Math.round(r.width)}x${Math.round(r.height)}`; });
await p.keyboard.press('Tab'); const f = await p.evaluate(() => { const e = document.activeElement, r = e.getBoundingClientRect(), cs = getComputedStyle(e); return `${e.textContent} ${Math.round(r.width)}x${Math.round(r.height)} at ${Math.round(r.left)},${Math.round(r.top)} outline ${cs.outlineStyle} ${cs.outlineWidth} color ${cs.color} on ${cs.backgroundColor}`; });
await p.keyboard.press('Enter'); await p.waitForTimeout(100); const after = await p.evaluate(() => `${location.hash} focus on <${document.activeElement.tagName.toLowerCase()}>`); await p.keyboard.press('Tab'); const next = await p.evaluate(() => { const e = document.activeElement; return `${e.tagName.toLowerCase()} "${(e.innerText || e.getAttribute('aria-label') || '').trim().slice(0, 20)}" inside main: ${!!e.closest('main')}`; });
console.log(`skip link: size before focus ${before}; first Tab → ${f}; Enter → ${after}; next Tab → ${next}`);
console.log('landmarks:', (await p.locator('body').ariaSnapshot()).split('\n').filter(l => /^- (banner|main|contentinfo|navigation|link "Skip)/.test(l)).join(' ; '));
await browser.close();
