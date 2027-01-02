#!/bin/sh
# Regenerate the site at chosen steps of the proof and compare neighbours, to show which
# migrations leave the generated pages unchanged. Run from anywhere; works on /tmp/dla/proof.
cd /tmp/dla/proof
export DEVELOPER_DIR=/Applications/Xcode-26.4.0.app/Contents/Developer
c() { git log dla-proof --format=%H --grep="$1" -1; }
CARD=$(c 'proof: Card'); BREAD=$(c 'proof: BreadcrumbTrail'); TEXT=$(c 'proof: TextStyle adopted')
gen() { git checkout -q -f "$1" && TZ=UTC swift run 21-dev >/dev/null 2>&1 && rm -rf "/tmp/dla/step-$2" && cp -R Websites/21-dev "/tmp/dla/step-$2"; }
gen "$CARD~1" before-card; gen "$CARD" card; gen "$BREAD" breadcrumb; gen "$TEXT~1" before-textstyle; gen "$TEXT" textstyle
git checkout -q -f dla-proof
{
echo "# Generated output compared between neighbouring steps of the proof (htmldiff.py)"
echo; echo "## Card: six hand-built cards replaced"; python3 -I /tmp/dla/scripts/htmldiff.py /tmp/dla/step-before-card /tmp/dla/step-card --show 0
echo; echo "## BreadcrumbTrail: four pages gain a visible trail; the search-engine data must not change"; python3 -I /tmp/dla/scripts/htmldiff.py /tmp/dla/step-card /tmp/dla/step-breadcrumb --show 40
echo; echo "## TextStyle: 22 size-and-weight pairs replaced"; python3 -I /tmp/dla/scripts/htmldiff.py /tmp/dla/step-before-textstyle /tmp/dla/step-textstyle --show 0
} > /tmp/dla/results20/step-diffs.txt 2>&1
/tmp/dla/scripts/regen.sh >/dev/null 2>&1
echo STEPS-DONE
