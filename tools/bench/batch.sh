#!/bin/bash
# batch.sh -- run a list of benchmarks on a DEV image from the build machine.
#
#   batch.sh <pi-address> <plan> <out-dir>
#
# Each plan line: <name> [| <bench.sh set arguments> [; <set arguments>]...]
#   e.g.  smoke300 | graph.xml 'smoke value' 300
# A part starting with "add " or "env " runs that bench.sh command instead
# of set.
# Before each run the Pi's settings go back to those found at setup
# (bench.sh reset); then the line's settings are applied. Lines starting
# with # are skipped. The frame logs and samples land in <out-dir>.
set -uo pipefail
PI=${1:?usage: batch.sh <pi-address> <plan> <out-dir>}
PLAN=${2:?plan}
OUT=${3:?out-dir}
END=${END:-100}
mkdir -p "$OUT"
SSH=(ssh -o BatchMode=yes -o ConnectTimeout=8
	-o StrictHostKeyChecking=accept-new -o UserKnownHostsFile="$HOME/.ssh/known_hosts_racesim"
	"root@$PI")

grep -v '^\s*\(#\|$\)' "$PLAN" | while IFS= read -r line; do
	name=$(echo "${line%%|*}" | xargs)
	sets=""
	[[ "$line" == *"|"* ]] && sets=${line#*|}
	cmd="/data/bench/bench.sh reset"
	IFS=';' read -ra parts <<< "$sets"
	for p in "${parts[@]}"; do
		p=$(echo "$p" | sed 's/^ *//; s/ *$//')
		[ -z "$p" ] && continue
		case "$p" in
		add\ *|env\ *) cmd="$cmd && /data/bench/bench.sh $p >/dev/null" ;;
		*) cmd="$cmd && /data/bench/bench.sh set $p >/dev/null" ;;
		esac
	done
	echo "$(date +%T) $name: $sets"
	if ! "${SSH[@]}" "$cmd && /data/bench/bench.sh run $name $END" < /dev/null; then
		echo "$(date +%T) $name: FAILED" >&2
		continue
	fi
	"${SSH[@]}" "cat /data/bench/out/$name.csv" < /dev/null > "$OUT/$name.csv"
	"${SSH[@]}" "cat /data/bench/out/$name.sys" < /dev/null > "$OUT/$name.sys"
	"${SSH[@]}" "cat /data/bench/out/$name.sim 2>/dev/null" < /dev/null > "$OUT/$name.sim"
	"${SSH[@]}" "cat /data/bench/out/$name.prof 2>/dev/null" < /dev/null > "$OUT/$name.prof"
	"${SSH[@]}" "cat /data/bench/game.log" < /dev/null > "$OUT/$name.log"
done
