// Links inside running text: is there a stray space before punctuation, an underline,
// and how far is the link colour from the text around it (WCAG 1.4.1 needs 3:1 or a non-colour cue).
// Usage: node inline.mjs <base-url> [path]
import { chromium } from 'playwright'; import { withCSP } from './csp.mjs';
const base = process.argv[2]; const path = process.argv[3] || '/packages/p256k/';
const browser = await chromium.launch(); const ctx = await browser.newContext({ viewport: { width: 1440, height: 900 } }); await withCSP(ctx);
const page = await ctx.newPage(); await page.goto(base + path, { waitUntil: 'load' });
const rows = await page.evaluate(() => {
  const lum = c => { const [r, g, b] = c.match(/[\d.]+/g).slice(0, 3).map(v => { v /= 255; return v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4; }); return 0.2126 * r + 0.7152 * g + 0.0722 * b; };
  const ratio = (a, b) => { const [x, y] = [lum(a), lum(b)].sort((p, q) => q - p); return (x + 0.05) / (y + 0.05); };
  const out = [];
  document.querySelectorAll('details').forEach(d => d.open = true);
  for (const a of document.querySelectorAll('body a')) {
    const block = a.parentElement; const own = a.innerText.trim();
    const siblings = [...block.childNodes].filter(n => n !== a && n.textContent.trim().length > 0);
    if (!own || getComputedStyle(a).display !== 'inline' || siblings.length === 0 || block.querySelector('h1,h2,h3,p,div')) continue; // not inside running text
    const around = block.innerText.replace(/\s+/g, ' ').trim();
    const cs = getComputedStyle(a); const ref = siblings.find(n => n.nodeType === 1) || block; const ps = getComputedStyle(ref);
    const i = around.indexOf(own); const after = around.slice(i + own.length, i + own.length + 2);
    out.push({ link: own, after, straySpace: /^ [.,;:!?)]/.test(after), underline: cs.textDecorationLine.includes('underline'), linkColor: cs.color, textColor: ps.color, linkVsText: +ratio(cs.color, ps.color).toFixed(2) });
  }
  return out;
});
for (const r of rows) console.log(JSON.stringify(r));
console.log(`${rows.length} links in running text | stray space before punctuation: ${rows.filter(r => r.straySpace).length} | underlined: ${rows.filter(r => r.underline).length} | below 3:1 against surrounding text and not underlined: ${rows.filter(r => !r.underline && r.linkVsText < 3).length}`);
await browser.close();
