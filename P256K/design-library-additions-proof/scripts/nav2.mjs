import { chromium } from 'playwright';
const base = process.argv[2]; const browser = await chromium.launch(); const ctx = await browser.newContext({ viewport: { width: 320, height: 800 } }); const page = await ctx.newPage(); await page.goto(base + '/packages/p256k/');
const cdp = await ctx.newCDPSession(page); await cdp.send('Accessibility.enable');
const dump = async label => { const { nodes } = await cdp.send('Accessibility.getFullAXTree'); const n = nodes.filter(n => ['DisclosureTriangle', 'Details', 'navigation'].includes(n.role?.value) || (n.role?.value === 'link' && ['Blog', 'P256K', 'Docs'].includes(n.name?.value) && !n.ignored)); console.log(label, n.map(x => `${x.role.value} "${x.name?.value ?? ''}" ${(x.properties || []).filter(p => ['expanded', 'focusable'].includes(p.name)).map(p => p.name + '=' + p.value.value).join(' ')}`).join(' | ')); };
await dump('closed:'); await page.locator('nav summary').click(); await dump('open:  ');
const cur = await cdp.send('Accessibility.getFullAXTree'); console.log('aria-current exposed:', cur.nodes.filter(n => (n.properties || []).some(p => p.name === 'current')).map(n => `${n.role.value} "${n.name.value}"`).slice(0, 4).join(', ') || '(not reported as a property by CDP)');
await page.locator('nav summary').click();
// would three links fit without a disclosure at 320px?
await page.addStyleTag({ content: 'nav > ul{display:flex !important;flex-wrap:wrap} nav details{display:none !important} header div.flex{flex-wrap:wrap}' });
const fit = await page.evaluate(() => { const h = document.querySelector('header'); const ul = document.querySelector('nav > ul'); const logo = document.querySelector('header a'); return { headerHeight: Math.round(h.getBoundingClientRect().height), overflow: document.documentElement.scrollWidth > innerWidth, sameRow: Math.abs(ul.getBoundingClientRect().top - logo.getBoundingClientRect().top) < 20, listWidth: Math.round(ul.getBoundingClientRect().width) }; });
console.log('collapse:.never simulated @320:', JSON.stringify(fit), '(header height with disclosure was 117)');
await browser.close();
