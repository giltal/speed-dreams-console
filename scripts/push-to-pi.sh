#!/bin/bash
# push-to-pi.sh -- copy files from the build's target tree onto a running
# development image (DEV=1: SSH), then restart the game. For quick tests
# without reflashing; the card's root is read-only, so it is remounted
# read-write for the copy and read-only again after the game restarts.
#
#   wsl bash scripts/push-to-pi.sh <pi-address> <path-in-target>...
#   e.g. push-to-pi.sh 10.100.102.83 /usr/lib/games/speed-dreams-2/lib/libtgfclient.so
#
# Key login as root (post-build.sh installs this machine's public key on DEV
# images). Nothing here types a password.
set -euo pipefail
PI=${1:?usage: push-to-pi.sh <pi-address> <path-in-target>...}
shift
[ $# -gt 0 ] || { echo "push-to-pi.sh: no files given" >&2; exit 1; }
TARGET=${TARGET:-$HOME/rpi5sim/output/target}
SSH=(ssh -o BatchMode=yes -o ConnectTimeout=8
	-o StrictHostKeyChecking=accept-new -o UserKnownHostsFile="$HOME/.ssh/known_hosts_racesim"
	root@"$PI")

n=0
for f in "$@"; do
	[ -f "$TARGET$f" ] || { echo "push-to-pi.sh: $TARGET$f not found" >&2; exit 1; }
	"${SSH[@]}" "cat > /data/push.$n" < "$TARGET$f"
	echo "uploaded $f ($(md5sum < "$TARGET$f" | cut -c1-32))"
	n=$((n + 1))
done

# Install, restart the game (it holds the old files open), back to read-only.
{
	echo 'set -e'
	echo 'mount -o remount,rw /dev/mmcblk0p2 /'
	n=0
	for f in "$@"; do
		echo "cp /data/push.$n '$f.new' && chmod $(stat -c %a "$TARGET$f") '$f.new' && mv '$f.new' '$f' && rm /data/push.$n"
		echo "echo \"installed $f (\$(md5sum < '$f' | cut -c1-32))\""
		n=$((n + 1))
	done
	cat <<'EOF'
sync
killall speed-dreams-2 2>/dev/null || true
i=0
while [ $i -lt 30 ]; do
	sleep 1; i=$((i + 1))
	mount -o remount,ro /dev/mmcblk0p2 / 2>/dev/null && break
done
grep ' / ' /proc/mounts
sleep 3
echo "game pid: $(pidof speed-dreams-2 || echo none)"
EOF
} | "${SSH[@]}" sh -s
