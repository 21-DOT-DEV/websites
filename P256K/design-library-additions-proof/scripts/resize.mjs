import { chromium } from 'playwright'; import { withCSP } from './csp.mjs';
const browser = await chromium.launch(); const ctx = await browser.newContext({ viewport: { width: 320, height: 700 } }); await withCSP(ctx);
const page = await ctx.newPage(); await page.goto(process.argv[2] + '/packages/p256k/', { waitUntil: 'load' });
await page.locator('nav summary').click();
const narrow = await page.evaluate(() => getComputedStyle(document.querySelector('header')).position);
await page.setViewportSize({ width: 1024, height: 700 }); await page.evaluate(() => scrollTo(0, 1500)); await page.waitForTimeout(200);
const wide = await page.evaluate(() => ({ position: getComputedStyle(document.querySelector('header')).position, top: Math.round(document.querySelector('header').getBoundingClientRect().top), detailsOpen: document.querySelector('details.nav-disclosure').open }));
console.log('menu opened at 320px: header', narrow, '| then widened to 1024px and scrolled 1500px:', JSON.stringify(wide));
await browser.close();
