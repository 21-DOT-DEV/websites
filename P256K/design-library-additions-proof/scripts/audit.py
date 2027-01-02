#!/usr/bin/env python3
"""Source audit of Sources/DesignSystem and Sources/21-dev. Usage: python3 -I audit.py <repo-root>"""
import re, sys, os, collections, json
root = sys.argv[1]
DS = os.path.join(root, 'Sources/DesignSystem'); SITE = os.path.join(root, 'Sources/21-dev'); TESTS = os.path.join(root, 'Tests')
def files(base):
    out = []
    for d, _, fs in os.walk(base):
        for f in sorted(fs):
            if f.endswith('.swift'): out.append(os.path.join(d, f))
    return sorted(out)
def read(p): return open(p, encoding='utf-8').read()
def rel(p): return os.path.relpath(p, root)
ds_files, site_files, test_files = files(DS), files(SITE), files(TESTS)
src = {p: read(p) for p in ds_files + site_files + test_files}
def strip_comments(t):  # drop // line comments (keeps strings containing // only approximately)
    return '\n'.join(('' if l.strip().startswith('//') else l) for l in t.split('\n'))
code = {p: strip_comments(t) for p, t in src.items()}
print('## files'); 
for name, fl in (('DesignSystem', ds_files), ('21-dev', site_files)):
    print(name, 'files', len(fl), 'lines', sum(src[p].count('\n') for p in fl))
by_folder = collections.Counter(rel(p).split('/')[2] for p in ds_files)
print('DesignSystem by folder', dict(by_folder))

# 1. parts and their use
decl = re.compile(r'^\s*(public |private |fileprivate |internal )?(struct|enum|func)\s+([A-Z]\w*)[<(:\s]', re.M)
parts = []
for p in ds_files:
    folder = rel(p).split('/')[2]
    for m in decl.finditer(code[p]):
        vis, kind, name = m.group(1) or 'internal ', m.group(2), m.group(3)
        if kind == 'func' and name != 'Tab': continue
        # nested Typography.X: detect extension Typography
        nested = 'extension Typography' in code[p] and name != 'Typography'
        parts.append(dict(name=name, kind=kind, vis=vis.strip(), folder=folder, file=rel(p), nested=nested))
def count_refs(name, fl, exclude=None, nested=False):
    pat = re.compile((r'Typography\.' if nested else r'(?<![\w.])') + re.escape(name) + r'\b')
    n = 0; where = collections.Counter()
    for p in fl:
        if p == exclude: continue
        c = len(pat.findall(code[p]))
        if c: n += c; where[os.path.basename(p)] += c
    return n, where
print('\n## parts: name | folder | visibility | refs in 21-dev | refs elsewhere in DesignSystem | refs in Tests')
rows = []
for d in parts:
    full = os.path.join(root, d['file'])
    s, _ = count_refs(d['name'], site_files, nested=d['nested'])
    i, _ = count_refs(d['name'], ds_files, exclude=full, nested=False)
    t, _ = count_refs(d['name'], test_files, nested=False)
    rows.append((d['folder'], d['name'], d['vis'], d['kind'], s, i, t))
for r in sorted(rows): print(' | '.join(str(x) for x in r))
pub = [r for r in rows if r[2] == 'public']
print('public declarations:', len(pub))
for folder in sorted(set(r[0] for r in pub)):
    fr = [r for r in pub if r[0] == folder]
    print(f'  {folder}: {len(fr)} public; unused by site AND by other DS files: {[r[1] for r in fr if r[4]==0 and r[5]==0]}; no test reference: {len([r for r in fr if r[6]==0])} -> {[r[1] for r in fr if r[6]==0]}')

# 2. raw class strings
cm = re.compile(r'ClassModifier\(add:\s*(.*?)\)\)?\s*$', re.M)
strlit = re.compile(r'"((?:[^"\\]|\\.)*)"')
print('\n## ClassModifier (raw Tailwind class escape hatch)')
tot = collections.Counter(); strings = collections.Counter(); where = collections.defaultdict(list); classes = collections.Counter()
for p in ds_files + site_files:
    for i, line in enumerate(code[p].split('\n'), 1):
        if 'ClassModifier(' in line:
            scope = 'DesignSystem' if p in ds_files else '21-dev'
            tot[scope] += 1; tot[rel(p)] += 1
            for s in strlit.findall(line.split('ClassModifier(', 1)[1]):
                strings[s] += 1; where[s].append(f'{rel(p)}:{i}')
                for c in s.split(): classes[c] += 1
print('call count DesignSystem:', tot['DesignSystem'], '21-dev:', tot['21-dev'])
print('per file:', [(os.path.basename(k), v) for k, v in tot.most_common() if k.endswith('.swift')])
print('distinct strings:', len(strings), 'strings used more than once:', sum(1 for v in strings.values() if v > 1))
for s, n in strings.most_common():
    if n > 1: print(f'  x{n} "{s[:110]}" @ {", ".join(where[s])}')
print('distinct classes inside raw strings:', len(classes), 'total class tokens:', sum(classes.values()))
print('top raw classes:', classes.most_common(30))
# cssClass / cssClasses string-returning tokens
print('string-returning style properties:', [(rel(p), m) for p in ds_files for m in re.findall(r'var (\w*[cC]lass\w*|backgroundColor|borderColor|textColor): String', code[p])])

# 3. colours
print('\n## colours')
pal = collections.Counter(); palfiles = collections.defaultdict(set)
for p in ds_files + site_files:
    for m in re.finditer(r'\.palette\(\.(\w+), darkness: (\d+)\)|Color\(\.(\w+), darkness: (\d+)\)', code[p]):
        k = f'{m.group(1) or m.group(3)}-{m.group(2) or m.group(4)}'; pal[k] += 1; palfiles[k].add(os.path.basename(p))
    for m in re.finditer(r'(?:textColor|background|border)\(\.(white|black)\b', code[p]): pal[m.group(1)] += 1
print('typed palette literals: total', sum(pal.values()), 'distinct', len(pal)); print(' ', pal.most_common())
allstr = collections.Counter(); colorcls = collections.Counter()
colre = re.compile(r'(?<![\w-])((?:[a-z-]+:)*!?(?:text|bg|border|from|via|to|ring|fill|stroke|shadow|ring-offset|decoration)-(?:slate|gray|zinc|neutral|stone|red|orange|amber|yellow|lime|green|emerald|teal|cyan|sky|blue|indigo|violet|purple|fuchsia|pink|rose)-\d{2,3}(?:/\d+)?|(?:[a-z-]+:)*!?(?:text|bg|border)-(?:white|black)(?:/\d+)?)(?![\w-])')
for p in ds_files + site_files:
    for s in strlit.findall(code[p]):
        for c in colre.findall(s): colorcls[c] += 1
print('colour classes inside string literals: total', sum(colorcls.values()), 'distinct', len(colorcls)); print(' ', colorcls.most_common())
hexes = collections.Counter(); hexwhere = collections.defaultdict(set)
for p in ds_files + site_files:
    for h in re.findall(r'#[0-9A-Fa-f]{6}\b|#[0-9A-Fa-f]{3}\b', code[p]):
        hexes[h.lower()] += 1; hexwhere[h.lower()].add(rel(p).split('/')[2] if p in ds_files else '21-dev')
icon_hex = sum(n for h, n in hexes.items() if hexwhere[h] == {'Icons'})
print('hex literals: total', sum(hexes.values()), 'distinct', len(hexes), '| inside Icons only:', icon_hex)
print('  non-icon hex:', {h: (n, sorted(hexwhere[h])) for h, n in hexes.items() if hexwhere[h] != {'Icons'}})
hues = collections.Counter()
for k, n in list(pal.items()) + list(colorcls.items()):
    m = re.search(r'(slate|gray|zinc|neutral|stone|red|orange|amber|yellow|lime|green|emerald|teal|cyan|sky|blue|indigo|violet|purple|fuchsia|pink|rose|white|black)', k)
    if m: hues[m.group(1)] += n
print('hue families (typed + string):', hues.most_common())

# 4. type sizes / weights
print('\n## type')
fs = collections.Counter(); fw = collections.Counter()
for p in ds_files + site_files:
    for m in re.findall(r'\.fontSize\(\.(\w+)', code[p]): fs[m] += 1
    for m in re.findall(r'\.fontWeight\(\.(\w+)', code[p]): fw[m] += 1
print('fontSize typed:', sum(fs.values()), fs.most_common()); print('fontWeight typed:', sum(fw.values()), fw.most_common())
tcls = collections.Counter()
for p in ds_files + site_files:
    for s in strlit.findall(code[p]):
        for c in re.findall(r'(?<![\w-])((?:[a-z]+:)*!?(?:text-(?:xs|sm|base|lg|xl|[2-9]xl)|font-(?:thin|light|normal|medium|semibold|bold|mono|sans)|leading-[\w.]+|tracking-\w+))(?![\w-])', s): tcls[c] += 1
print('type classes in strings:', sum(tcls.values()), tcls.most_common())
# (size, weight, colour) triples on consecutive modifier chains
combo = collections.Counter(); combowhere = collections.defaultdict(list)
chain = re.compile(r'((?:\s*\.(?:fontSize|fontWeight|textColor)\([^\n]*\)\s*(?://[^\n]*)?\n){2,})')
for p in ds_files + site_files:
    for m in chain.finditer(src[p]):
        blk = m.group(1)
        size = re.search(r'\.fontSize\(\.(\w+)\)', blk)  # unconditional only
        weight = re.search(r'\.fontWeight\(\.(\w+)\)', blk)
        colour = re.search(r'\.textColor\((?:\.palette\(\.(\w+), darkness: (\d+)\)|\.(\w+))\)', blk)
        if size:
            key = (size.group(1), weight.group(1) if weight else '-', (f'{colour.group(1)}-{colour.group(2)}' if colour and colour.group(1) else (colour.group(3) if colour else '-')))
            combo[key] += 1; combowhere[key].append(f'{os.path.basename(p)}:{src[p][:m.start()].count(chr(10))+1}')
print('text style combos (fontSize, fontWeight, textColor) in modifier chains: total', sum(combo.values()), 'distinct', len(combo))
for k, n in combo.most_common(): print(f'  x{n} {k} @ {", ".join(combowhere[k][:8])}')

# 5. spacing
print('\n## spacing')
sp = collections.Counter(); 
for p in ds_files + site_files:
    for m in re.finditer(r'\.(padding|margin)\((?:\.(\w+), )?(\d+|\.auto)', code[p]): sp[m.group(3)] += 1
    for m in re.finditer(r'[VH]Stack\((?:alignment: \.\w+, )?spacing: (\d+)', code[p]): sp[m.group(1)] += 1
    for m in re.finditer(r'flexGap\(\.\w, width: (\d+)', code[p]): sp[m.group(1)] += 1
print('typed spacing values (padding/margin/stack spacing/flexGap): total', sum(sp.values()), 'distinct', len(sp)); print(' ', sorted(sp.items(), key=lambda kv: (kv[0]=='.auto', int(kv[0]) if kv[0].isdigit() else 0)))
spc = collections.Counter()
for p in ds_files + site_files:
    for s in strlit.findall(code[p]):
        for c in re.findall(r'(?<![\w-])((?:[a-z]+:)*-?(?:p|px|py|pt|pb|pl|pr|m|mx|my|mt|mb|ml|mr|gap|space-[xy])-[\d.]+)(?![\w-])', s): spc[c] += 1
print('spacing classes in strings:', sum(spc.values()), spc.most_common())
# container pattern
cont = []
for p in ds_files + site_files:
    t = src[p]
    for m in re.finditer(r'\.padding\(\.horizontal, 16\)[^\n]*\n\s*\.padding\(\.horizontal, 24, condition: [^\n]*\n(\s*\.padding\(\.horizontal, 32, condition: [^\n]*\n)?', t):
        cont.append(f'{rel(p)}:{t[:m.start()].count(chr(10))+1}' + ('' if m.group(1) else ' (2-step)'))
print('responsive gutter pattern px-4 / sm:px-6 / lg:px-8:', len(cont)); [print('  ', c) for c in cont]
mw = collections.Counter()
for p in ds_files + site_files:
    for m in re.findall(r'frame\(maxWidth: \.(\w+)\)', code[p]): mw['frame:' + m] += 1
    for m in re.findall(r'maxWidth\.cssClass', code[p]): mw['MaxWidth.cssClass'] += 1
    for m in re.findall(r'"[^"]*\b(max-w-[\w\[\]]+)', code[p]): mw['string:' + m] += 1
print('max-width expressions:', mw.most_common())
vp = collections.Counter()
for p in ds_files + site_files:
    for m in re.findall(r'\.padding\(\.vertical, (\d+)\)', code[p]): vp[m] += 1
print('vertical section padding values:', vp.most_common())

# 6. motion
print('\n## motion')
mo = collections.Counter()
for p in ds_files + site_files:
    for m in re.findall(r'duration-\d+|\d*\.?\d+s ease[\w-]*|transition-\w+|\.transition\(\.\w+\)|ease-[\w-]+|animate-\w+|hover:scale-\[[^\]]+\]|motion-(?:reduce|safe)', code[p]): mo[m] += 1
print(mo.most_common())

# 7. RawHTML, inline JS, AttributeModifier
print('\n## RawHTML / raw attributes / inline script')
for p in ds_files + site_files:
    for i, line in enumerate(code[p].split('\n'), 1):
        if 'RawHTML(' in line: print('  RawHTML', f'{rel(p)}:{i}', line.strip()[:90])
am = collections.Counter(); amf = collections.Counter()
for p in ds_files + site_files:
    for m in re.findall(r'AttributeModifier\("([\w:-]+)"', code[p]):
        am[m] += 1
        if '/Icons/' not in p: amf[m] += 1
print('AttributeModifier attribute names (all):', sum(am.values()), am.most_common()); print('  outside Icons:', sum(amf.values()), amf.most_common())
for p in ds_files + site_files:
    for i, line in enumerate(code[p].split('\n'), 1):
        if 'navigator.clipboard' in line or 'action:' in line and 'Button' in code[p].split('\n')[i-2]: print('  inline JS', f'{rel(p)}:{i}')
aria = collections.Counter()
for p in ds_files + site_files:
    for m in re.findall(r'aria-[\w-]+|accessibilityLabel|"role"|sr-only|focus-visible|focus:[\w-]+|tabindex', code[p]): aria[m] += 1
print('accessibility-related tokens in source:', aria.most_common())
todo = [(rel(p), i) for p in ds_files for i, l in enumerate(src[p].split('\n'), 1) if 'TODO: Missing Slipstream' in l]
print('"TODO: Missing Slipstream API" comments:', len(todo), [f'{os.path.basename(a)}:{b}' for a, b in todo])
uuid = [(rel(p), i) for p in ds_files for i, l in enumerate(code[p].split('\n'), 1) if 'UUID()' in l]
print('UUID() in DesignSystem:', uuid)
