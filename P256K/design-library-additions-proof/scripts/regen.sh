#!/bin/sh
# Regenerate the site in the proof clone the way CI does, then compile the CSS.
set -e
cd /tmp/dla/proof
export DEVELOPER_DIR=/Applications/Xcode-26.4.0.app/Contents/Developer
TZ=UTC swift run 21-dev 2>&1 | grep -E "PageAudit|ClassAudit|ContrastAudit|rror|❌" || true
cp Resources/21-dev/_headers.prod Websites/21-dev/_headers
swift package --disable-sandbox tailwindcss --input Resources/21-dev/static/style.input.css --output Websites/21-dev/static/style.css --config Resources/21-dev/tailwind.config.cjs --minify 2>&1 | grep -E "Done|rror" || true
