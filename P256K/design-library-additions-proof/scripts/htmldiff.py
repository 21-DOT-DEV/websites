#!/usr/bin/env python3
"""Compare two generated site folders. Class names inside each class attribute are sorted
first, so a change in the order modifiers were applied does not count as a difference.
Usage: htmldiff.py BEFORE AFTER [--show N]"""
import sys, re, os, difflib
a, b = sys.argv[1], sys.argv[2]
show = int(sys.argv[sys.argv.index('--show') + 1]) if '--show' in sys.argv else 6
def norm(text):
    text = re.sub(r'class="([^"]*)"', lambda m: 'class="' + ' '.join(sorted(m.group(1).split())) + '"', text)
    return re.sub(r'>\s*<', '>\n<', text).split('\n')
def files(root):
    out = []
    for d, _, fs in os.walk(root):
        for f in fs:
            if f.endswith(('.html', '.txt', '.xml', '.md')):
                out.append(os.path.relpath(os.path.join(d, f), root))
    return sorted(out)
fa, fb = files(a), files(b)
for f in sorted(set(fa) ^ set(fb)):
    print('ONLY IN', 'BEFORE' if f in fa else 'AFTER', f)
same = diff = 0
for f in sorted(set(fa) & set(fb)):
    ta, tb = open(os.path.join(a, f), encoding='utf-8').read(), open(os.path.join(b, f), encoding='utf-8').read()
    if ta == tb:
        same += 1; continue
    na, nb = norm(ta), norm(tb)
    if na == nb:
        same += 1; print('SAME AFTER SORTING CLASSES', f); continue
    diff += 1
    d = [l for l in difflib.unified_diff(na, nb, lineterm='', n=0) if not l.startswith(('---', '+++', '@@'))]
    print('DIFFERENT', f, f'({sum(1 for l in d if l.startswith("-"))} lines removed, {sum(1 for l in d if l.startswith("+"))} added)')
    for l in d[:show]:
        print('   ', l[:300])
print(f'{same} files identical, {diff} different')
