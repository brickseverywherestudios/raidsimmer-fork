#!/bin/bash
# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.
#
# Runs one headless check against a fresh AnoMech test host: starts mekfork's ExternalPeerHost on
# its own port, waits for its session code, runs the check against it, prints the check's results.
#   tools/anomech_host_check.sh SEED PORT [CHECK] [SECONDS]
#     CHECK: a tools/*.tscn (default anomech_fb_test); SECONDS the check runs (default 50).
# Environment:
#   SCENARIO  the host's scenario class (default FruP5FulgentBladeScenario), e.g.
#             FruP3UltimateRelativityScenario for anomech_ur_test
#   MORTAL    1 for a host whose deaths count and reach the client (default 0)
#   EXTRA     more arguments for the check, e.g. --test-arena, --test-kills, --anomech-debug
#   GODOT     the Godot console executable (default: godot on PATH)
#   MEKFORK   the mekfork checkout, with the fru-sim-harness branch built (default ../mekfork)
#   OUT       where each port's logs go (default $TMPDIR/anomech-checks)
# Several can run at once on different ports.
SEED=$1; PORT=$2; TEST=${3:-anomech_fb_test}; SECS=${4:-50}
REPO=$(cd "$(dirname "$0")/.." && pwd)
MEKFORK=${MEKFORK:-$REPO/../mekfork}
GODOT=${GODOT:-godot}
H=${OUT:-${TMPDIR:-/tmp}/anomech-checks}/h-$PORT
mkdir -p "$H"; rm -f "$H/harness-code.txt" "$H/harness.log"
winpath() { command -v cygpath > /dev/null && cygpath -w "$1" || echo "$1"; }
( cd "$MEKFORK" && ANOMECH_HARNESS_DIR=$(winpath "$H") ANOMECH_HARNESS_SECONDS=$((SECS+30)) ANOMECH_HARNESS_PORT=$PORT \
  ANOMECH_HARNESS_SEED=$SEED ANOMECH_HARNESS_SCENARIO=${SCENARIO:-FruP5FulgentBladeScenario} ANOMECH_HARNESS_MORTAL=${MORTAL:-0} \
  dotnet test tests/AnoMech.Tests/AnoMech.Tests.csproj --no-build --filter "FullyQualifiedName~ExternalPeerHost" -v q > "$H/dotnet.out" 2>&1 ) &
for i in $(seq 1 180); do [ -s "$H/harness-code.txt" ] && break; sleep 1; done
if [ ! -s "$H/harness-code.txt" ]; then echo "the test host gave no session code; see $H/dotnet.out"; wait; exit 1; fi
# A check that fails to compile never quits: the timeout ends it.
cd "$REPO" && timeout $((SECS+60)) "$GODOT" --headless --path . "res://tools/$TEST.tscn" -- \
  --test-relay=ws://127.0.0.1:$PORT --test-code-file="$(winpath "$H/harness-code.txt")" --test-seconds=$SECS $EXTRA > "$H/godot.out" 2>&1
CODE=$?
grep -E '^\[test\]|SCRIPT ERROR' "$H/godot.out" | sort | uniq -c | sort -rn | sed 's/^ *1 //' | cut -c1-600
echo "seed $SEED: godot exit=$CODE (logs in $H)"
wait
