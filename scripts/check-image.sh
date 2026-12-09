#!/bin/bash
# check-image.sh -- what a built image carries, read from its root file
# system (no card needed). Run after build.sh, before publishing.
#
#   wsl bash scripts/check-image.sh            # the release image
#   DEV=1 wsl bash scripts/check-image.sh      # the development image
#   FULL=1 ...                                 # with every car and track
#
# Reads output/images/rootfs.ext4 of the last build (debugfs, read-only), so
# run it right after the build whose image it is meant to check. Exits 1 if
# any check failed.
set -uo pipefail

OUT=${OUT:-$HOME/rpi5sim/output}
I=$OUT/images/rootfs.ext4
DIR=$(cd "$(dirname "$0")/.." && pwd)
NAME=sdcard$([ "${DEV:-0}" = 1 ] && echo -dev)$([ "${FULL:-0}" = 1 ] && echo -full)
XZ=$DIR/firmware/rpi5/$NAME.img.xz
SD=/usr/share/games/speed-dreams-2
fails=0
pass() { echo "PASS  $*"; }
fail() { echo "FAIL  $*"; fails=$((fails + 1)); }

[ -f "$I" ] || { echo "FAIL  no $I: build first"; exit 1; }
ls_names() { debugfs -R "ls -p $1" "$I" 2>/dev/null | awk -F/ 'NF > 5 && $6 != "." && $6 != ".." { print $6 }'; }
has() { ls_names "$1" | grep -qx "$2"; }
expect() { # expect <present|absent> <dir> <name> <why>
	if has "$2" "$3"; then [ "$1" = present ] && pass "$2/$3 ($4)" || fail "$2/$3 should not be there ($4)"
	else [ "$1" = absent ] && pass "no $2/$3 ($4)" || fail "$2/$3 missing ($4)"; fi
}

echo "== $NAME: $(stat -c %s "$XZ" 2>/dev/null | awk '{ printf "%.0f MB compressed", $1 / 1e6 }'), built $(stat -c %y "$I" | cut -d. -f1)"
[ "$(stat -c %Y "$XZ" 2>/dev/null || echo 0)" -ge "$(stat -c %Y "$I")" ] \
	&& pass "$NAME.img.xz is from this build" || fail "$NAME.img.xz is older than rootfs.ext4 (another build since?)"

expect present /etc/ssl/certs ca-certificates.crt "HTTPS downloads"
expect present /usr/lib libssl.so.3 "HTTPS downloads"
expect present /usr/sbin ntpd "clock over the network"
expect present /etc/init.d S41time "starts ntpd"
expect present /usr/sbin resizepart "/data grows on the first boot"
expect present /sbin resize2fs "/data grows on the first boot"
debugfs -R "cat /etc/network/interfaces" "$I" 2>/dev/null | grep -q 'iface eth0 inet dhcp' \
	&& pass "Ethernet by DHCP" || fail "no DHCP on eth0 in /etc/network/interfaces"
expect present $SD/data/menu drivermenu.xml "game v2.4.2-racesim.5 or later"
debugfs -R "cat /usr/sbin/racesim-session" "$I" 2>/dev/null | grep -q '^share_downloads ' \
	&& pass "racesim-session shares the downloads between profiles" \
	|| fail "racesim-session does not share the downloads (older than v2.4.2-racesim.6)"
debugfs -R "cat /etc/init.d/rcK" "$I" 2>/dev/null | grep -q 'killall -KILL speed-dreams-2' \
	&& pass "rcK stops the game before unmounting /data (no journal replay at boot)" \
	|| fail "rcK does not stop the game: /data is replayed at every boot"
debugfs -R "cat /etc/init.d/S40network" "$I" 2>/dev/null | grep -q 'ifup -a .*&$' \
	&& pass "network starts in the background" \
	|| fail "S40network waits for DHCP before the game starts"
if [ "${DEV:-0}" = 1 ]; then
	expect present /usr/sbin dropbear "SSH on the development image"
else
	expect absent /usr/sbin dropbear "no SSH in a release"
	expect absent /usr/bin strace "development tool"
	expect absent /etc dropbear "no SSH host keys in a release"
fi

cars=$(ls_names $SD/cars/models | wc -l)
tracks=0
for c in $(ls_names $SD/tracks); do tracks=$((tracks + $(ls_names $SD/tracks/$c | wc -l))); done
if [ "${FULL:-0}" = 1 ]; then
	[ "$cars" -gt 50 ] && [ "$tracks" -gt 50 ] && pass "full: $cars cars, $tracks tracks built in" \
		|| fail "full image with only $cars cars, $tracks tracks"
else
	[ "$cars" -eq 1 ] && [ "$tracks" -eq 1 ] && pass "slim: $(ls_names $SD/cars/models) and $(for c in $(ls_names $SD/tracks); do ls_names $SD/tracks/$c; done) built in" \
		|| fail "slim image with $cars cars, $tracks tracks built in (expected 1 and 1)"
fi

echo "== $fails failed"
[ $fails -eq 0 ]
