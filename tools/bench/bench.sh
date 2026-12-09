#!/bin/sh
# bench.sh -- graphics benchmarks on a DEV image (run on the Pi, as root).
#
#   bench.sh setup              back up the Guest's settings, install the
#                               benchmark race, idle the game (display free)
#   bench.sh reset              the settings found at setup again
#   bench.sh set <file> <attr> <value> [num]
#                               set an attribute in the Guest's config/<file>
#   bench.sh env <VAR=value>    a variable for the game in the next runs
#   bench.sh add <file> <after-attr> <attr> <value>
#                               add a numeric setting after each <after-attr>
#   bench.sh run <name> [end-s] [swap-interval]
#                               one benchmark race; frame log in
#                               /data/bench/out/<name>.csv, temperatures and
#                               clocks in <name>.sys, the time in the AI
#                               drivers and the physics in <name>.sim
#   bench.sh teardown           restore the settings, back to the normal game
#
# The race quits by itself at simulation time <end-s> (default 100).
set -e
D=/data/bench
CFG=/data/home/.speed-dreams-2/config
RUN=/run/racesim
mkdir -p $D/out $D/orig

case "$1" in
setup)
	for f in graph.xml screen.xml raceman/quickrace.xml; do
		[ -f "$D/orig/$(basename $f)" ] || cp "$CFG/$f" "$D/orig/$(basename $f)"
	done
	cp $D/bench-race.xml $CFG/raceman/quickrace.xml
	if ! grep -q ' /usr/sbin/racesim-session ' /proc/mounts; then
		cp $D/bench-session.sh $RUN/bench-session.sh
		chmod 755 $RUN/bench-session.sh
		mount --bind $RUN/bench-session.sh /usr/sbin/racesim-session
	fi
	killall speed-dreams-2 2>/dev/null || true
	echo "bench: set up"
	;;
reset)
	# Back to the settings found at setup, the camera on the benchmark car.
	cp "$D/orig/graph.xml" "$CFG/graph.xml"
	cp "$D/orig/screen.xml" "$CFG/screen.xml"
	cp $D/bench-race.xml $CFG/raceman/quickrace.xml
	sed -i 's|\(<attstr name="current driver" val="\)[^"]*"|\1Giulia Fontana"|' "$CFG/graph.xml"
	rm -f "$D/extra.env"
	;;
env)
	# A variable for the game in the next runs (until reset).
	echo "export $2" >> "$D/extra.env"
	;;
set)
	f=$CFG/$2; a=$3; v=$4
	grep -q "name=\"$a\"" "$f" || { echo "bench: no '$a' in $f" >&2; exit 1; }
	sed -i "s|\(<att[a-z]* name=\"$a\"[^>]*val=\"\)[^\"]*\"|\1$v\"|" "$f"
	# num: store it as a number (a setting the game reads with GfParmGetNum
	# but finds stored as a string falls back to its default).
	[ "${5:-}" = num ] && sed -i "s|<attstr \(name=\"$a\"\)|<attnum \1|" "$f"
	grep "name=\"$a\"" "$f"
	;;
add)
	# A setting the file lacks: a number after each <after-attr> line.
	f=$CFG/$2; after=$3; a=$4; v=$5
	sed -i "/name=\"$after\"/a\\      <attnum name=\"$a\" val=\"$v\"/>" "$f"
	grep -c "name=\"$a\"" "$f"
	;;
run)
	name=$2; end=${3:-100}; swap=${4:-}
	# The game's per-frame logs go to RAM and are moved to the SD card
	# after the race: a write to the SD card can stall the game.
	csv=$RUN/$name.csv; sys=$D/out/$name.sys
	rm -f "$D/out/$name.csv" "$sys" "$D/out/$name.sim" "$D/out/$name.prof" $RUN/bench.done
	{
		echo "export RACESIM_FPSLOG=$csv"
		echo "export RACESIM_BENCH_END=$end"
		echo "export RACESIM_SIMLOG=$RUN/$name.sim"
		echo "export RACESIM_FRAMEPROF=$RUN/$name.prof"
		[ -n "$swap" ] && echo "export RACESIM_SWAP_INTERVAL=$swap"
		[ -f "$D/extra.env" ] && cat "$D/extra.env"
		true
	} > $RUN/bench.env
	echo "-s quickrace" > $RUN/bench.args
	# Once a second: uptime, SoC temperature (m°C), CPU clock (kHz), then
	# busy and total jiffies of each core (cpu0..cpu3), then the GPU's
	# render and binner run time and its clock (ns, V3D gpu_stats), then the
	# game's main thread and whole process CPU time (jiffies).
	GS=/sys/devices/platform/axi/1002000000.v3d/gpu_stats
	( while :; do
		l="$(cut -d' ' -f1 /proc/uptime) $(cat /sys/class/thermal/thermal_zone0/temp) $(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq)"
		l="$l $(awk '/^cpu[0-9]/ { t=0; for (i=2;i<=NF;i++) t+=$i; printf "%d %d ", t-$5-$6, t }' /proc/stat)"
		l="$l $(awk '$1=="render" { r=$4; ts=$2 } $1=="bin" { b=$4 } END { print r, b, ts }' $GS 2>/dev/null)"
		# The game's main thread and whole process: utime+stime (jiffies).
		p=$(pidof speed-dreams-2 || true)
		if [ -n "$p" ]; then
			l="$l $(awk '{ print $14+$15 }' /proc/$p/task/$p/stat 2>/dev/null || echo 0)"
			l="$l $(awk '{ print $14+$15 }' /proc/$p/stat 2>/dev/null || echo 0)"
		else
			l="$l 0 0"
		fi
		echo "$l"
		sleep 1
	  done > "$sys" ) &
	sampler=$!
	t=0
	while [ ! -f $RUN/bench.done ] && [ $t -lt 400 ]; do sleep 2; t=$((t+2)); done
	kill $sampler 2>/dev/null || true
	for x in csv sim prof; do
		[ -f "$RUN/$name.$x" ] && mv -f "$RUN/$name.$x" "$D/out/$name.$x"
	done
	if [ -f $RUN/bench.done ]; then
		echo "bench: $name done (status $(cat $RUN/bench.done), $t s)"
	else
		echo "bench: $name timed out" >&2
		killall -9 speed-dreams-2 2>/dev/null || true
		exit 1
	fi
	;;
teardown)
	for f in graph.xml screen.xml; do cp "$D/orig/$f" "$CFG/$f"; done
	cp "$D/orig/quickrace.xml" "$CFG/raceman/quickrace.xml"
	rm -f $RUN/bench.args $RUN/bench.env
	if grep -q ' /usr/sbin/racesim-session ' /proc/mounts; then
		umount /usr/sbin/racesim-session
	fi
	killall speed-dreams-2 2>/dev/null || true
	echo "bench: back to the normal game"
	;;
*)
	sed -n '2,17p' "$0"; exit 1 ;;
esac
