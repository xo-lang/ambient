#!/bin/bash
# Durable events survive SIGKILL: runs testdata/crash, kills it at a random
# moment ROUNDS times (default 40), then checks that every task it reported is
# saved and that each saved task has exactly one message. A variant that saves
# the task and the event separately must fail, or the test proves nothing.
# First, 20 times, 12 processes start at once on a database that does not exist
# yet: each must succeed (migrations take a lock).
set -euo pipefail
cd "$(dirname "$0")/.."
XO=${XO_BIN:-xo}; ROUNDS=${ROUNDS:-40}
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
"$XO" build -o "$t/crash" ./testdata/crash

failed=0
for ((r = 0; r < 20; r++)); do
	pids=()
	for ((i = 0; i < 12; i++)); do "$t/crash" finish "$t/start$r.db" > /dev/null 2>> "$t/start.err" & pids+=($!); done
	for p in "${pids[@]}"; do wait "$p" || failed=$((failed + 1)); done
done
echo "first starts: $failed of 240 failed"
[ "$failed" = 0 ] || { echo "FAIL: processes that start together collide"; head -2 "$t/start.err"; exit 1; }

run() { # NAME: kills, then prints "TASKS MESSAGES DISTINCT LOST"
	local db=$t/$1.db out=$t/$1.out i pid; : > "$out"
	for ((i = 0; i < ROUNDS; i++)); do
		"$t/crash" work "$db" "$i" >> "$out" 2>> "$t/$1.err" & pid=$!
		sleep "0.$(printf %03d $((60 + RANDOM % 200)))"
		kill -9 "$pid"; wait "$pid" 2>/dev/null || true
	done
	"$t/crash" finish "$db" > "$t/$1.fin"
	tail -n +2 "$t/$1.fin" | sort > "$t/$1.saved"
	# The last line of a killed run may be cut short: whole titles only.
	grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' "$out" | sort -u > "$t/$1.said"
	echo "$(head -1 "$t/$1.fin") $(comm -23 "$t/$1.said" "$t/$1.saved" | wc -l | tr -d ' ')"
}

run good > "$t/g" & g=$!
CRASH_BROKEN=1 run broken > "$t/b" & b=$!
wait "$g"; wait "$b"
read -r tasks msgs distinct lost < "$t/g"
echo "good: $tasks tasks, $msgs messages, $distinct distinct, $lost reported but lost; errors: $(wc -l < "$t/good.err" | tr -d ' ')"
read -r bt bm _ _ < "$t/b"
echo "broken: $bt tasks, $bm messages"
[ "$tasks" -gt "$ROUNDS" ] || { echo "FAIL: too few tasks to mean anything"; exit 1; }
[ "$tasks" = "$msgs" ] && [ "$msgs" = "$distinct" ] && [ "$lost" = 0 ] || { echo "FAIL: a message is missing or doubled"; head -3 "$t/good.err"; exit 1; }
[ "$bt" != "$bm" ] || { echo "FAIL: the broken variant was not caught"; exit 1; }
echo "ok: crash_test ($ROUNDS kills)"
