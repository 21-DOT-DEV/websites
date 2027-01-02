#!/usr/bin/env python3
"""Static audit of generated HTML/CSS. Usage: python3 -I html_audit.py <site-dir>"""
import sys, os, re, collections, gzip
from html.parser import HTMLParser
site = sys.argv[1]
pages = []
for d, _, fs in os.walk(site):
    for f in fs:
        if f.endswith('.html'): pages.append(os.path.join(d, f))
pages.sort()
VOID = {'meta','link','br','img','input','hr','path','rect','circle','stop','base','source'}
class P(HTMLParser):
    def __init__(s):
        super().__init__(convert_charrefs=True); s.tags=collections.Counter(); s.classes=collections.Counter(); s.attrs=collections.Counter(); s.heads=[]; s.stack=[]; s.cur=None
        s.imgs=[]; s.svgs=0; s.svg_hidden=0; s.svg_named=0; s.links=[]; s.buttons=[]; s.inline=[]; s.ids=collections.Counter(); s.empty_id=0; s.classattrs=collections.Counter()
        s.landmarks=collections.Counter(); s.textbuf=None; s.p_in_pre=0; s.inputs=[]; s.labels=[]; s.meta=[]; s.depth_svg=0; s.open=[]
    def handle_starttag(s, tag, attrs):
        a = dict(attrs); s.tags[tag]+=1
        for k,_ in attrs: s.attrs[k]+=1
        if 'class' in a and a['class'] is not None:
            s.classattrs[a['class']]+=1
            for c in a['class'].split(): s.classes[c]+=1
        if 'id' in a:
            if a['id']=='' : s.empty_id+=1
            else: s.ids[a['id']]+=1
        if tag in ('h1','h2','h3','h4','h5','h6'): s.cur=[tag,'']; 
        if tag in ('main','nav','header','footer','aside','section','article'): s.landmarks[tag]+=1
        if tag=='img': s.imgs.append(a)
        if tag=='svg':
            s.svgs+=1
            if a.get('aria-hidden')=='true': s.svg_hidden+=1
            if a.get('aria-label') or a.get('role')=='img': s.svg_named+=1
        if tag=='a': s.links.append([a,'',False]); 
        if tag=='button': s.buttons.append([a,'']); 
        for k,v in attrs:
            if k.startswith('on'): s.inline.append((tag,k,(v or '')[:60]))
        if tag=='input': s.inputs.append(a)
        if tag=='label': s.labels.append([a,''])
        if tag=='meta': s.meta.append(a)
        if tag=='p' and 'pre' in s.open: s.p_in_pre+=1
        if tag not in VOID: s.open.append(tag)
        if tag=='svg' and s.links and s.open.count('a'): s.links[-1][2]=True
    def handle_endtag(s, tag):
        if s.cur and tag==s.cur[0]: s.heads.append(tuple(s.cur)); s.cur=None
        if tag in s.open:
            while s.open and s.open.pop()!=tag: pass
    def handle_data(s, data):
        if s.cur: s.cur[1]+=data
        if 'a' in s.open and s.links: s.links[-1][1]+=data
        if 'button' in s.open and s.buttons: s.buttons[-1][1]+=data
        if 'label' in s.open and s.labels: s.labels[-1][1]+=data
allclasses=collections.Counter(); classattr_total=collections.Counter(); 
print('page | bytes | gzip | elements | class attrs | class tokens | distinct classes | h-outline | landmarks(main/nav/header/footer) | svgs(hidden/named) | inline handlers | empty id | dup ids | p-in-pre')
tot=collections.Counter()
for pg in pages:
    raw=open(pg,'rb').read(); p=P(); p.feed(raw.decode('utf-8'))
    rel=os.path.relpath(pg,site)
    outline=' '.join(h[0][1] for h in p.heads)
    dup=[k for k,v in p.ids.items() if v>1]
    print(f"{rel} | {len(raw)} | {len(gzip.compress(raw,9))} | {sum(p.tags.values())} | {sum(p.classattrs.values())} | {sum(p.classes.values())} | {len(p.classes)} | {outline} | {p.landmarks['main']}/{p.landmarks['nav']}/{p.landmarks['header']}/{p.landmarks['footer']} | {p.svgs}({p.svg_hidden}/{p.svg_named}) | {len(p.inline)} | {p.empty_id} | {dup} | {p.p_in_pre}")
    allclasses.update(p.classes); classattr_total.update(p.classattrs)
    classbytes=sum(len(k)*v for k,v in p.classattrs.items())
    tot['bytes']+=len(raw); tot['classbytes']+=classbytes
    nameless=[(a.get('href','')[:50]) for a,t,svg in p.links if not t.strip() and not a.get('aria-label')]
    btn_nameless=[a for a,t in p.buttons if not t.strip() and not a.get('aria-label')]
    blank=[a.get('href','')[:40] for a,t,_ in p.links if a.get('target')=='_blank']
    norel=[a.get('href','')[:40] for a,t,_ in p.links if a.get('target')=='_blank' and 'noopener' not in (a.get('rel') or '')]
    img_noalt=[a.get('src') for a in p.imgs if 'alt' not in a]
    og_name=[m.get('name') for m in p.meta if (m.get('name') or '').startswith('og:')]
    og_prop=[m.get('property') for m in p.meta if (m.get('property') or '').startswith('og:')]
    aria=[(k,v) for k,v in p.attrs.items() if k.startswith('aria') or k in ('role','tabindex')]
    print(f"    links={len(p.links)} nameless-links={len(nameless)} {nameless[:4]} buttons={len(p.buttons)} nameless-buttons={len(btn_nameless)} target=_blank={len(blank)} without rel=noopener={len(norel)} img={len(p.imgs)} img-without-alt={img_noalt} og-as-name={len(og_name)} og-as-property={len(og_prop)} aria/role attrs={aria} class-attr-bytes={classbytes} ({100*classbytes//len(raw)}% of page)")
    for h in p.heads[:0]: print('      ',h)
    if rel in ('index.html','packages/p256k/index.html'):
        print('    headings:', [(h[0], h[1].strip()[:45]) for h in p.heads])
        print('    inline handlers:', p.inline[:3])
        print('    inputs:', [(a.get('type'),a.get('id'),a.get('class')) for a in p.inputs][:8]); print('    labels:', [(a.get('for'),t.strip()) for a,t in p.labels][:8])
print('\nall pages: distinct classes', len(allclasses), 'class tokens', sum(allclasses.values()), 'html bytes', tot['bytes'], 'class-attr bytes', tot['classbytes'], f"({100*tot['classbytes']//tot['bytes']}%)")
print('most repeated identical class attribute values:'); 
for k,v in classattr_total.most_common(14): print(f'  x{v} [{len(k)}B] {k[:150]}')
css=open(os.path.join(site,'static/style.css'),'rb').read(); csst=css.decode()
print('\nstyle.css bytes', len(css), 'gzip', len(gzip.compress(css,9)))
# classes used in HTML but with no rule in CSS
def esc(c): return re.sub(r'([^a-zA-Z0-9_-])', lambda m:'\\'+m.group(1), c)
missing=[c for c in allclasses if ('.'+esc(c)) not in csst]
print('classes in HTML with no matching selector in style.css:', len(missing), sorted(missing))
print('dark: rules in css:', len(re.findall(r'prefers-color-scheme:\s*dark', csst)), '| motion-reduce/prefers-reduced-motion:', len(re.findall(r'prefers-reduced-motion', csst)), '| focus-visible:', csst.count('focus-visible'), '| :focus rules:', len(re.findall(r':focus\b', csst)), '| @media min-width breakpoints:', sorted(set(re.findall(r'min-width:\s*(\d+px)', csst))))
print('colours in css (hex/rgb distinct):', len(set(re.findall(r'rgb\([^)]*\)|#[0-9a-fA-F]{3,8}\b', csst))))
print('transition/animation durations in css:', collections.Counter(re.findall(r'(?:transition-duration|animation-duration):\s*([\d.]+m?s)|transition:[^;}]*?([\d.]+m?s)', csst)).most_common())
print('font-size declarations:', collections.Counter(re.findall(r'font-size:\s*([\d.]+rem|[\d.]+px|[\d.]+em)', csst)).most_common())
