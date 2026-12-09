#!/bin/bash
# release-test.sh -- sanity checks of a freshly flashed card, over SSH.
#
#   wsl bash scripts/release-test.sh <pi-address> [fresh|full]
#
#   fresh  right after the first boot, before anything is downloaded
#   full   after "Download all" in the game (the default): every car and
#          track of the server's catalogue must be installed
#
# Needs SSH, so it runs on the DEV image (DEV=1: the release image plus
# dropbear and strace) built from the same commits as the release. The
# steps around it (flashing, what to do on the TV) are in
# docs/release-test.md.
#
# Prints one line per check (PASS / WARN / FAIL / INFO) and exits 1 if
# any check failed. Key login as root, as push-to-pi.sh; nothing here types
# a password. A reflashed card has a new host key: the old one is dropped
# from the known_hosts file this script uses.
set -euo pipefail

PI=${1:?usage: release-test.sh <pi-address> [fresh|full]}
PHASE=${2:-full}
case $PHASE in fresh|full) ;; *) echo "release-test.sh: phase is fresh or full" >&2; exit 2 ;; esac

CATALOGUE_URL=https://www.speed-dreams.net/assets.json  # the game's default (config: url0)
KNOWN=$HOME/.ssh/known_hosts_racesim
ssh-keygen -R "$PI" -f "$KNOWN" >/dev/null 2>&1 || true
SSH=(ssh -o BatchMode=yes -o ConnectTimeout=8
	-o StrictHostKeyChecking=accept-new -o UserKnownHostsFile="$KNOWN"
	root@"$PI")

# The catalogue, as "<dir under the game's data> <revision>" lines.
catalogue=$(curl -fsS --max-time 30 "$CATALOGUE_URL" | python3 -c '
import json, sys
d = json.load(sys.stdin)
for t in d.get("tracks", []):
    print("tracks/%s/%s %s" % (t["category"], t["directory"], t["revision"]))
for c in d.get("cars", []):
    print("cars/models/%s %s" % (c["directory"], c["revision"]))
') || { echo "FAIL  catalogue: cannot fetch $CATALOGUE_URL from this PC"; exit 1; }

echo "== release test ($PHASE) of $PI, $(date '+%Y-%m-%d %H:%M')"
echo "INFO  catalogue: $(grep -c '^tracks/' <<< "$catalogue") tracks, $(grep -c '^cars/' <<< "$catalogue") cars"

"${SSH[@]}" "cat > /tmp/catalogue.txt" <<< "$catalogue"
sed -n '/^#--- on the Pi ---$/,$p' "$0" | "${SSH[@]}" "PHASE=$PHASE sh -s"
exit $?

#--- on the Pi ---
# BusyBox sh from here on.
fails=0 warns=0
pass() { echo "PASS  $*"; }
warn() { echo "WARN  $*"; warns=$((warns + 1)); }
fail() { echo "FAIL  $*"; fails=$((fails + 1)); }
info() { echo "INFO  $*"; }

SD=/usr/share/games/speed-dreams-2
HOME_SD=/data/home/.speed-dreams-2
LOG=/data/log/speed-dreams.log

echo "-- system"
info "kernel $(uname -r), up $(cut -d. -f1 /proc/uptime) s"
[ -f $SD/data/menu/drivermenu.xml ] && pass "game: v2.4.2-racesim.5 or later (driver screen present)" \
	|| fail "game: older than v2.4.2-racesim.5 (no drivermenu.xml)"
grep -q ' / ext4 ro[ ,]' /proc/mounts && pass "root filesystem is read-only" || fail "root filesystem is not read-only"
grep -q ' /data ext4 rw[ ,]' /proc/mounts && pass "/data mounted (ext4, read-write)" || fail "/data is not mounted read-write"

# Partition 3 reaches the end of the card (aligned to 4 MiB), and its file
# system fills it.
disk=$(cat /sys/block/mmcblk0/size)
p3start=$(cat /sys/block/mmcblk0/mmcblk0p3/start)
p3size=$(cat /sys/block/mmcblk0/mmcblk0p3/size)
gap=$((disk - p3start - p3size))
card_mb=$((disk / 2048)); p3_mb=$((p3size / 2048))
if [ $gap -lt 8192 ]; then pass "/data partition grown to the end of the card ($p3_mb of $card_mb MiB)"
else fail "/data partition not grown: $p3_mb MiB, $((gap / 2048)) MiB left at the end of the card"; fi
fs_kb=$(df -k /data | awk 'NR == 2 { print $2 }')
if [ $((fs_kb * 100 / (p3size / 2))) -ge 90 ]; then pass "/data file system fills its partition ($((fs_kb / 1024)) MiB)"
else fail "/data file system not resized: $((fs_kb / 1024)) MiB in a $p3_mb MiB partition"; fi

dmesg | grep 'S01base' | sed 's/^/INFO  boot: /'
if dmesg | grep -q -i -E 'EXT4-fs error|I/O error|mmc0: .*(error|timeout)|Buffer I/O'; then
	fail "kernel log has storage errors:"; dmesg | grep -i -E 'EXT4-fs error|I/O error|mmc0: .*(error|timeout)|Buffer I/O' | head -5 | sed 's/^/      /'
else pass "no storage errors in the kernel log"; fi
if dmesg | grep -q -i -E 'under-?voltage|throttl'; then
	warn "power: under-voltage or throttling in the kernel log (power supply?)"
else pass "no under-voltage in the kernel log"; fi
cpu_t=$(cat /sys/class/thermal/thermal_zone0/temp 2>/dev/null || echo 0)
info "CPU temperature $((cpu_t / 1000)) C"

echo "-- network and clock"
ip4=$(ip -4 -o addr show eth0 2>/dev/null | awk '{ print $4 }')
[ -n "$ip4" ] && pass "Ethernet up: $ip4" || fail "Ethernet has no IPv4 address"
ip route | grep -q '^default' && pass "default route: $(ip route | awk '/^default/ { print $3; exit }')" || fail "no default route"
if ping -c 1 -W 3 www.speed-dreams.net 2>/dev/null | grep -q '^PING'; then pass "DNS: www.speed-dreams.net resolves"
else fail "DNS: www.speed-dreams.net does not resolve"; fi
[ "$(date +%Y)" -ge 2026 ] && pass "clock set: $(date -u '+%Y-%m-%d %H:%M UTC')" || fail "clock not set ($(date -u)): no NTP?"
pidof ntpd >/dev/null && pass "ntpd running" || fail "ntpd not running"
[ -s /etc/ssl/certs/ca-certificates.crt ] && pass "CA certificates present" || fail "no CA certificates (HTTPS downloads fail)"

echo "-- game"
pidof speed-dreams-2 >/dev/null && pass "game running" || fail "game not running"
# racesim-defaults writes nothing on the very first start (no settings yet).
[ -f $HOME_SD/racesim-defaults.done ] && pass "console defaults recorded (racesim-defaults.done)" 	|| info "no racesim-defaults.done yet (normal until the game's second start)"
if [ -f $LOG ]; then
	starts=$(grep -c 'starting Speed Dreams' $LOG)
	info "game started $starts time(s) since the card was flashed; last: $(grep 'starting Speed Dreams' $LOG | tail -1 | sed 's/^=== //')"
	bad=$(grep 'Speed Dreams exited with status' $LOG | grep -v -c 'status 0$')
	[ "$bad" -eq 0 ] && pass "no game exit with an error status" \
		|| fail "game exited with an error $bad time(s): $(grep 'exited with status' $LOG | grep -v 'status 0$' | tail -3 | tr '\n' ' ')"
	if grep -q -E 'Segmentation fault|Aborted|core dumped|terminate called' $LOG; then
		fail "crash in the game log: $(grep -E 'Segmentation fault|Aborted|core dumped|terminate called' $LOG | tail -1)"
	else pass "no crash in the game log"; fi
else fail "no game log ($LOG)"; fi

nroot_cars=$(ls -d $SD/cars/models/*/ 2>/dev/null | wc -l)
nroot_tracks=$(ls -d $SD/tracks/*/*/ 2>/dev/null | wc -l)
[ "$nroot_cars" -eq 1 ] && [ "$nroot_tracks" -eq 1 ] && pass "slim image: 1 car and 1 track built in" \
	|| warn "built in: $nroot_cars car(s), $nroot_tracks track(s) (the slim image has 1 and 1; FULL=1 has all)"

echo "-- profiles"
for d in $HOME_SD/profiles/*/; do
	[ -f "$d/profile.xml" ] || continue
	info "profile $(basename "$d"): $(sed -n 's/.*name="name" val="\([^"]*\)".*/\1/p' "$d/profile.xml" | head -1)"
done
# Downloads are shared: a profile's cars/ and tracks/ link to the Guest's.
nprof=0 unshared=""
for d in $HOME_SD/profiles/*/; do
	[ -f "$d/profile.xml" ] || continue
	nprof=$((nprof + 1))
	for s in cars tracks; do
		[ -L "$d$s" ] && [ "$(readlink "$d$s")" = "../../$s" ] || unshared="$unshared $(basename "$d")/$s"
	done
done
if [ -z "$unshared" ]; then [ $nprof -gt 0 ] && pass "all $nprof profile(s) share the downloads (links to the Guest's)"
else fail "not linked to the shared downloads:$unshared"; fi
info "starts as: $(cat $HOME_SD/profiles/last 2>/dev/null | sed 's/^$/the Guest/' || echo 'the Guest (no profiles/last)')"

echo "-- downloads"
installed=0 missing=0 outdated=0 missing_list=""
while read -r dir rev; do
	[ -n "$dir" ] || continue
	if [ -f "$HOME_SD/$dir/.revision" ]; then
		have=$(head -n 1 "$HOME_SD/$dir/.revision")
		if [ "$have" -ge "$rev" ] 2>/dev/null; then installed=$((installed + 1))
		else outdated=$((outdated + 1)); missing_list="$missing_list $dir(r$have<r$rev)"; fi
	elif [ -d "$SD/$dir" ]; then
		installed=$((installed + 1))   # built into the image
	else
		missing=$((missing + 1)); missing_list="$missing_list $dir"
	fi
done < /tmp/catalogue.txt
total=$(grep -c . /tmp/catalogue.txt)
if [ "$PHASE" = full ]; then
	if [ $missing -eq 0 ] && [ $outdated -eq 0 ]; then pass "catalogue: all $total installed"
	else fail "catalogue: $installed of $total installed, $missing missing, $outdated outdated:$(echo "$missing_list" | cut -c1-400)"; fi
else
	info "catalogue: $installed of $total installed"
fi

big=$(find $HOME_SD/tmp -type f -size +1024k 2>/dev/null | wc -l)
tmp_kb=$(du -sk $HOME_SD/tmp 2>/dev/null | cut -f1)
[ "$big" -eq 0 ] && pass "no zips left in tmp/ (${tmp_kb:-0} KiB)" || fail "$big zip(s) left in tmp/ (${tmp_kb} KiB)"
used=$(df -m /data | awk 'NR == 2 { print $3 }'); free=$(df -m /data | awk 'NR == 2 { print $4 }')
mib() { [ -d "$1" ] && du -sm "$1" | cut -f1 || echo 0; }
info "/data: $used MiB used, $free MiB free; downloaded cars $(mib $HOME_SD/cars/models) MiB, tracks $(mib $HOME_SD/tracks) MiB"
[ "$free" -ge 1024 ] && pass "/data has room left (${free} MiB)" || warn "/data nearly full (${free} MiB free)"
if [ -f $LOG ]; then
	nf=$(grep -c 'Fetch failed\|unexpected HTTP status' $LOG)
	[ "$nf" -eq 0 ] && pass "no failed transfers in the game log" \
		|| warn "$nf failed transfer(s) in the game log (network; pressing Download all again retries): $(grep 'Fetch failed\|unexpected HTTP status' $LOG | tail -2 | tr '\n' ' ')"
	ne=$(grep -c -E 'remove\(3\)|rmdir_r .* failed|Failed to (rename|remove)|check_hash|hash mismatch' $LOG)
	[ "$ne" -eq 0 ] && pass "no install errors in the game log" \
		|| fail "$ne install error(s) in the game log: $(grep -E 'remove\(3\)|rmdir_r .* failed|Failed to (rename|remove)|check_hash|hash mismatch' $LOG | tail -2 | tr '\n' ' ')"
fi

rm -f /tmp/catalogue.txt
echo "== $fails failed, $warns warning(s)"
[ $fails -eq 0 ]
