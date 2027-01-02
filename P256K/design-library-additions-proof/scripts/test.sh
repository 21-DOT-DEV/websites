#!/bin/sh
# Run the test suite in the proof clone with a watchdog, so a looping test cannot stall the session.
# Usage: test.sh [filter]   Prints failures and the summary line.
cd /tmp/dla/proof
export DEVELOPER_DIR=/Applications/Xcode-26.4.0.app/Contents/Developer
LOG=/tmp/dla/test.log
if [ -n "$1" ]; then swift test --filter "$1" > $LOG 2>&1 & else swift test --parallel > $LOG 2>&1 & fi
PID=$!
( sleep ${WATCHDOG:-420}; pkill -f swiftpm-testing-helper; echo "WATCHDOG FIRED" >> $LOG ) > /dev/null 2>&1 &
WD=$!
wait $PID
pkill -P $WD > /dev/null 2>&1; kill $WD > /dev/null 2>&1
grep -E "✘|error:|Test run|WATCHDOG" $LOG | cut -c1-${WIDTH:-360} | head -${LINES_MAX:-25}
