import { chromium } from 'playwright'; import { withCSP } from './csp.mjs';
const browser = await chromium.launch(); const ctx = await browser.newContext({ viewport: { width: 320, height: 700 } }); await withCSP(ctx);
const page = await ctx.newPage(); await page.goto(process.argv[2] + '/blog/', { waitUntil: 'load' });
const r = await page.evaluate(() => { const card = [...document.querySelectorAll('div')].find(d => d.className.includes('shadow-lg')); const col = card.parentElement.getBoundingClientRect();
  const out = [{ what: 'column', w: Math.round(col.width) }, { what: 'card', w: Math.round(card.getBoundingClientRect().width), cls: card.className }];
  for (const el of card.querySelectorAll('*')) { const b = el.getBoundingClientRect(); if (b.width > col.width - 64 + 0.5) out.push({ tag: el.tagName.toLowerCase(), w: Math.round(b.width), cls: (el.getAttribute('class') || '').slice(0, 70), text: el.textContent.trim().slice(0, 40), ws: getComputedStyle(el).whiteSpace }); }
  return out; });
for (const x of r) console.log(JSON.stringify(x));
await browser.close();
