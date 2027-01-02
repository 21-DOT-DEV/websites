#!/usr/bin/env python3
"""Mutation checks: break one line of a new part, run its tests, expect failures, restore the file.
Usage: python3 -I mutate.py   (run from anywhere; works on /tmp/dla/proof)"""
import subprocess, os, re, sys
ROOT = '/tmp/dla/proof/'
ENV = dict(os.environ, DEVELOPER_DIR='/Applications/Xcode-26.4.0.app/Contents/Developer')
M = [
 ('CalendarDate', 'Sources/DesignSystem/Models/CalendarDate.swift', 'Self.monthNames[month - 1]', 'Self.monthNames[month % 12]', 'CalendarDateTests'),
 ('CalendarDate (leap rule)', 'Sources/DesignSystem/Models/CalendarDate.swift', 'year % 100 != 0) || year % 400 == 0', 'year % 100 != 0) || year % 1000 == 0', 'CalendarDateTests'),
 ('WordmarkIcon', 'Sources/DesignSystem/Icons/WordmarkIcon.swift', 'let first = 140 - 26', 'let first = 141 - 26', 'WordmarkIconTests'),
 ('PackageFacts', 'Sources/DesignSystem/Models/PackageFacts.swift', "'~> \\(version)'", "'~> 0.25.1'", 'PackageFactsTests'),
 ('FAQ Markdown', 'Sources/DesignSystem/Models/FAQModels.swift', 'return "[\\(inner)](\\(href))"', 'return inner', 'FAQMarkdownTests'),
 ('InlineText', 'Sources/DesignSystem/Foundations/InlineText.swift', 'Link(text, destination: url).textDecoration(.underline).focusRing()', 'Link(text, destination: url).focusRing()', 'InlineTextTests'),
 ('ExternalLink', 'Sources/DesignSystem/Components/ExternalLink.swift', 'if newTab { attributes["rel"] = NewTab.rel }', 'if false { attributes["rel"] = NewTab.rel }', 'ExternalLinkTests'),
 ('Motion', 'Sources/DesignSystem/Tokens/MotionTokens.swift', 'transition-duration: 0.01ms !important;', 'transition-duration: 150ms !important;', 'MotionTokenTests'),
 ('Card', 'Sources/DesignSystem/Components/Card.swift', 'background(.palette(.gray, darkness: 50)).border(.palette(.gray, darkness: 200)).cornerRadius(corners)', 'background(.palette(.gray, darkness: 50)).cornerRadius(corners)', 'CardTests'),
 ('BreadcrumbTrail', 'Sources/DesignSystem/Models/Schema/BreadcrumbListSchema+BreadcrumbTrail.swift', 'BreadcrumbItemSchema(position: index + 1,', 'BreadcrumbItemSchema(position: index + 2,', 'BreadcrumbTrailTests'),
 ('CodeBlock', 'Sources/DesignSystem/Components/CodeBlock.swift', '.modifier(AttributeModifier(["tabindex": "0", "role": "region"]))', '.modifier(AttributeModifier(["role": "region"]))', 'CodeBlockTests'),
 ('CodeBlock (word boundary)', 'Sources/DesignSystem/Components/CodeBlock.swift', 'if !startsInsideWord && !endsInsideWord { return range }', 'return range', 'CodeBlockTests'),
 ('ClassAudit', 'Sources/DesignSystem/Audit/ClassAudit.swift', '!styled.contains(name) && !allowing.contains(name)', '!styled.contains(where: { $0.hasPrefix(name) }) && !allowing.contains(name)', 'ClassAuditTests'),
 ('ContrastAudit', 'Sources/DesignSystem/Audit/ContrastAudit.swift', 'let required = try isLargeText(element) ? 3.0 : 4.5', 'let required = try isLargeText(element) ? 3.0 : 3.0', 'ContrastAuditTests'),
 ('ContrastAudit (inheritance)', 'Sources/DesignSystem/Audit/ContrastAudit.swift', '            current = element.parent()\n        }\n        return (fallback, start)', '            current = nil\n        }\n        return (fallback, start)', 'ContrastAuditTests'),
 ('TextStyle', 'Sources/DesignSystem/Foundations/TextStyle.swift', 'case .title1: fontSize(.fourXLarge).fontWeight(.bold)', 'case .title1: fontSize(.extraExtraExtraLarge).fontWeight(.bold)', 'TextStyleTests'),
 ('PageAudit newTabRel', 'Sources/DesignSystem/Audit/PageAudit.swift', 'if rel.isDisjoint(with: ["noopener", "noreferrer"])', 'if rel.isDisjoint(with: ["noopener", "noreferrer", "nofollow"])', 'ExternalLinkTests|PageAuditTests'),
]
caught = 0
ONLY = sys.argv[1:]
for name, path, old, new, suite in M:
    if ONLY and not any(o in name for o in ONLY): continue
    src = open(ROOT + path).read()
    if src.count(old) != 1:
        print(f'SKIP {name}: pattern found {src.count(old)} times'); continue
    open(ROOT + path, 'w').write(src.replace(old, new))
    try:
        out = subprocess.run(['swift', 'test', '--filter', suite], cwd=ROOT, env=ENV, capture_output=True, text=True, timeout=150)
        text = out.stdout + out.stderr
        m = re.search(r'Test run with (\d+) tests? in \d+ suites? (passed|failed) after [\d.]+ seconds(?: with (\d+) issues?)?', text)
        if 'error:' in text and not m:
            print(f'BUILD ERROR {name}: ' + [l for l in text.split('\n') if 'error:' in l][0][:160])
        elif m and m.group(2) == 'failed':
            failed = len(set(re.findall(r'✘ Test "?([^"\n]+?)"? (?:recorded|failed)', text)))
            caught += 1; print(f'CAUGHT  {name}: {m.group(3)} failed assertion(s) in {m.group(1)} tests  [{old[:50]!r} -> {new[:50]!r}]')
        else:
            print(f'MISSED  {name}: tests passed with the bug in place')
    except subprocess.TimeoutExpired:
        subprocess.run(['pkill', '-f', 'swiftpm-testing-helper']); print(f'TIMED OUT {name}: the test run did not finish')
    finally:
        open(ROOT + path, 'w').write(src)
print(f'{caught} of {len(M)} mutations caught')
