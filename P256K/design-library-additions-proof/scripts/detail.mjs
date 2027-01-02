// Contrast pairs, keyboard walk, reduced motion, computed gutters. Usage: node detail.mjs <base-url>
import { chromium } from 'playwright'; import { AxeBuilder } from '@axe-core/playwright';
const base = process.argv[2]; const browser = await chromium.launch();
const paths = ['/', '/packages/', '/packages/p256k/', '/blog/', '/blog/hello-world/', '/404.html'];
for (const scheme of ['light', 'dark']) {
  const ctx = await browser.newContext({ viewport: { width: 1440, height: 900 }, colorScheme: scheme }); const pairs = new Map();
  for (const p of paths) { const page = await ctx.newPage(); await page.goto(base + p);
    const r = await new AxeBuilder({ page }).withRules(['color-contrast']).analyze();
    for (const v of r.violations) for (const n of v.nodes) { const d = n.any[0]?.data; if (!d) continue; const k = `${d.fgColor} on ${d.bgColor} = ${d.contrastRatio}:1 (needs ${d.expectedContrastRatio}) ${d.fontSize} ${d.fontWeight}`; const e = pairs.get(k) || { n: 0, pages: new Set(), ex: n.html.slice(0, 70) }; e.n++; e.pages.add(p); pairs.set(k, e); }
    // incomplete (cannot determine) count
    if (p === '/packages/p256k/') console.log(scheme, 'p256k contrast incomplete (needs review):', r.incomplete.reduce((a, v) => a + v.nodes.length, 0));
    await page.close(); }
  console.log(`\n== failing contrast pairs, ${scheme}, 1440px`); for (const [k, e] of [...pairs].sort((a, b) => b[1].n - a[1].n)) console.log(`x${e.n} on ${e.pages.size} page(s): ${k} e.g. ${e.ex}`);
  await ctx.close();
}
// dark-mode visual inconsistency: which elements change background between light and dark
{ const res = {}; for (const scheme of ['light', 'dark']) { const ctx = await browser.newContext({ viewport: { width: 1440, height: 900 }, colorScheme: scheme }); const page = await ctx.newPage(); await page.goto(base + '/packages/p256k/');
  res[scheme] = await page.evaluate(() => [...document.querySelectorAll('body *')].map(e => getComputedStyle(e).backgroundColor + '|' + getComputedStyle(e).color)); await ctx.close(); }
  let diff = 0; res.light.forEach((v, i) => { if (v !== res.dark[i]) diff++; }); console.log(`\n== dark mode: ${diff} of ${res.light.length} elements on /packages/p256k/ change colour under prefers-color-scheme: dark; body background stays`, ); }
// keyboard walk
async function walk(path, width, max = 60) { const ctx = await browser.newContext({ viewport: { width, height: 900 } }); const page = await ctx.newPage(); await page.goto(base + path); const stops = [];
  for (let i = 0; i < max; i++) { await page.keyboard.press('Tab'); const s = await page.evaluate(() => { const e = document.activeElement; if (!e || e === document.body) return null; const cs = getComputedStyle(e); const r = e.getBoundingClientRect();
      const lab = e.id ? document.querySelector(`label[for="${e.id}"]`) : null; const lcs = lab ? getComputedStyle(lab) : null;
      return { tag: e.tagName.toLowerCase(), type: e.type || '', id: e.id, text: (e.innerText || e.getAttribute('aria-label') || '').trim().slice(0, 28), outline: cs.outlineStyle + ' ' + cs.outlineWidth, ring: cs.boxShadow === 'none' ? 'none' : 'shadow', w: Math.round(r.width), h: Math.round(r.height), labelOutline: lcs ? lcs.outlineStyle + ' ' + lcs.outlineWidth + ' / ' + (lcs.boxShadow === 'none' ? 'none' : 'shadow') : '' }; });
    if (!s) break; stops.push(s); if (stops.length > 3 && s.tag === stops[0].tag && s.text === stops[0].text && s.id === stops[0].id) { stops.pop(); break; } }
  await ctx.close(); return stops; }
for (const [p, w] of [['/', 320], ['/packages/p256k/', 320], ['/packages/p256k/', 1440]]) { const s = await walk(p, w, 80);
  console.log(`\n== Tab walk ${p} @${w}px: ${s.length} stops; menu toggle reachable: ${s.some(x => x.id === 'menu-toggle')}; nav links reachable: ${s.some(x => x.text === 'Blog')}`);
  console.log('  first 8:', s.slice(0, 8).map(x => `${x.tag}${x.type ? ':' + x.type : ''}${x.id ? '#' + x.id : ''}"${x.text}" outline=${x.outline} ring=${x.ring} ${x.w}x${x.h}${x.labelOutline ? ' label=' + x.labelOutline : ''}`).join('\n            '));
  console.log('  stops with no visible outline AND no ring:', s.filter(x => (x.outline.startsWith('none') || x.outline.endsWith(' 0px')) && x.ring === 'none').length, '| radio stops:', s.filter(x => x.type === 'radio').map(x => `${x.id} self=${x.outline}/${x.ring} ${x.w}x${x.h} label=${x.labelOutline}`).join('; '));
  console.log('  targets under 24x24 CSS px:', s.filter(x => x.w < 24 || x.h < 24).map(x => `${x.tag}${x.id ? '#' + x.id : ''}"${x.text}" ${x.w}x${x.h}`).join('; ')); }
// tabs keyboard + a11y tree
{ const ctx = await browser.newContext({ viewport: { width: 1440, height: 900 } }); const page = await ctx.newPage(); await page.goto(base + '/packages/p256k/');
  await page.focus('#install-tab-0'); await page.keyboard.press('ArrowRight'); const sel = await page.evaluate(() => ({ checked: document.querySelector('input[name="install-tabs"]:checked').id, visible: [...document.querySelectorAll('[id^="install-content-"]')].filter(e => getComputedStyle(e).display !== 'none').map(e => e.id) }));
  console.log('\n== Tabs: ArrowRight from install-tab-0 →', JSON.stringify(sel));
  const snap = await page.locator('#install-tab-0').locator('xpath=..').ariaSnapshot(); console.log('  aria snapshot of the install tabs:\n' + snap.split('\n').slice(0, 14).map(l => '    ' + l).join('\n'));
  const acc = await page.locator('details').first().ariaSnapshot(); console.log('  aria snapshot of first accordion item:\n' + acc.split('\n').slice(0, 6).map(l => '    ' + l).join('\n'));
  const foot = await page.locator('a[href^="https://github.com/21-DOT-DEV"][target]').last().ariaSnapshot(); console.log('  aria snapshot of footer GitHub link: ' + foot);
  const btn = await page.locator('button').first().ariaSnapshot(); console.log('  aria snapshot of first copy button: ' + btn);
  // copy button under CSP
  await ctx.grantPermissions(['clipboard-read', 'clipboard-write']); await page.evaluate(() => navigator.clipboard.writeText('SENTINEL')); await page.locator('button').first().click(); console.log('  clipboard after clicking copy under production CSP:', JSON.stringify(await page.evaluate(() => navigator.clipboard.readText())));
  await ctx.close(); }
// gutters + reduced motion
{ const ctx = await browser.newContext({ viewport: { width: 320, height: 900 }, reducedMotion: 'reduce' }); const page = await ctx.newPage(); await page.goto(base + '/');
  const g = await page.evaluate(() => [...document.querySelectorAll('.px-4.px-6')].map(e => getComputedStyle(e).paddingLeft)); console.log('\n== gutters @320px for elements carrying both px-4 and px-6:', JSON.stringify(g));
  await page.goto(base + '/packages/p256k/'); const m = await page.evaluate(() => { let n = 0, tot = 0; for (const e of document.querySelectorAll('body *')) { const d = getComputedStyle(e).transitionDuration; if (d && d.split(',').some(x => parseFloat(x) > 0)) { n++; } tot++; } return { withTransition: n, tot }; });
  console.log('== reduced motion requested: elements still carrying a non-zero transition-duration on /packages/p256k/:', JSON.stringify(m));
  const wide = await page.evaluate(() => [...document.querySelectorAll('body *')].filter(e => e.getBoundingClientRect().right > window.innerWidth + 1).slice(0, 6).map(e => e.tagName.toLowerCase() + '.' + (e.className.baseVal ?? e.className).toString().split(' ').slice(0, 4).join('.') + ' right=' + Math.round(e.getBoundingClientRect().right)));
  console.log('== elements overflowing 320px viewport on /packages/p256k/:', JSON.stringify(wide)); await ctx.close(); }
await browser.close();
