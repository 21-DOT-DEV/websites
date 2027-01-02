// Header geometry and menu behaviour at four widths. Usage: node header.mjs <base-url> [path]
import { chromium } from 'playwright'; import { withCSP } from './csp.mjs';
const base = process.argv[2]; const path = process.argv[3] || '/packages/p256k/'; const browser = await chromium.launch();
for (const width of [320, 768, 1024, 1440]) {
  const ctx = await browser.newContext({ viewport: { width, height: 700 } }); await withCSP(ctx);
  const page = await ctx.newPage(); await page.goto(base + path, { waitUntil: 'load' });
  const geo = () => page.evaluate(() => { const r = e => { if (!e) return null; const b = e.getBoundingClientRect(); return b.width ? [Math.round(b.left), Math.round(b.top), Math.round(b.width), Math.round(b.height)] : null; };
    const h = document.querySelector('header'); return { header: r(h), position: getComputedStyle(h).position, logo: r(h.querySelector('a')), links: [...h.querySelectorAll('nav > ul a')].map(r), button: r(h.querySelector('summary')), panelLinks: [...h.querySelectorAll('details ul a')].map(r), mainTop: Math.round(document.querySelector('main').getBoundingClientRect().top), docWidth: document.documentElement.scrollWidth }; });
  const closed = await geo(); console.log(width, 'closed', JSON.stringify(closed));
  if (closed.button) {
    await page.keyboard.press('Tab'); await page.keyboard.press('Tab'); await page.keyboard.press('Tab');
    const onButton = await page.evaluate(() => document.activeElement.tagName); await page.keyboard.press('Enter');
    const open = await geo(); console.log(width, 'open  ', JSON.stringify(open), 'third Tab lands on', onButton);
    const logoHit = await page.evaluate(() => { const a = document.querySelector('header a'); const b = a.getBoundingClientRect(); const top = document.elementFromPoint(b.left + b.width / 2, b.top + b.height / 2); return a.contains(top); });
    const overlap = open.panelLinks.length && open.mainTop < open.panelLinks.at(-1)[1] + open.panelLinks.at(-1)[3];
    const cdp = await ctx.newCDPSession(page); const { nodes } = await cdp.send('Accessibility.getFullAXTree');
    const disc = nodes.filter(n => /Disclosure|button/i.test(n.role?.value || '') && n.name?.value === 'Menu').map(n => `${n.role.value} expanded=${n.properties?.find(p => p.name === 'expanded')?.value.value}`);
    console.log(width, 'logo still clickable:', logoHit, '| open panel overlaps main:', !!overlap, '| tree:', JSON.stringify(disc));
    const names = []; for (let i = 0; i < 4; i++) { await page.keyboard.press('Tab'); names.push(await page.evaluate(() => (document.activeElement.textContent || '').trim().slice(0, 24))); }
    console.log(width, 'next four Tab stops:', JSON.stringify(names));
  }
  await ctx.close();
}
await browser.close();
