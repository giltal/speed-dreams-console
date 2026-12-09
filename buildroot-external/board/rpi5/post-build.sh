#!/bin/sh
#
# post-build, Raspberry Pi 5 race simulator: shape target/ and check the
# invariants the image depends on. Runs after target/ is populated and before
# the filesystem images are made. Fails the build rather than ship an image
# that cannot work.
#
# Buildroot's target/ is INCREMENTAL: removing an overlay file or a package
# does not delete what an earlier build installed. Clean known-stale paths here.
#
# Arguments (Buildroot): $1 = TARGET_DIR, then BR2_ROOTFS_POST_SCRIPT_ARGS
# ("-c <genimage.cfg>").

set -e
TARGET_DIR="$1"
FW="$BINARIES_DIR/rpi-firmware"
GENIMAGE=
while [ $# -gt 1 ]; do
	[ "$2" = "-c" ] && GENIMAGE="$3"
	shift
done

fail() {
	echo "post-build.sh (rpi5): ERROR: $*" >&2
	exit 1
}

# --- Init scripts: a whitelist ---------------------------------------------
# Packages install their own S??* scripts (syslogd, klogd, sysctl, seedrng,
# network, ...). Each costs boot time before the game can start, and several
# write to the root filesystem, which is read-only here. Keep only ours, plus
# what the development fragment (board/rpi5/dev.fragment) asks for.
keep="S01base S10audio S20powerkeyd S40network S41time"
if grep -q '^BR2_PACKAGE_DROPBEAR=y' "$BR2_CONFIG"; then
	keep="$keep S50dropbear"
fi
for s in "$TARGET_DIR"/etc/init.d/S??*; do
	[ -e "$s" ] || continue
	n=$(basename "$s")
	case " $keep " in
		*" $n "*) ;;
		*) echo "post-build.sh (rpi5): removing init script $n"; rm -f "$s" ;;
	esac
done
for s in $keep; do
	[ -x "$TARGET_DIR/etc/init.d/$s" ] || fail "init script $s missing or not executable"
done

# --- Extra cars and tracks: only in a FULL=1 image ---------------------------
# target/ is incremental: after a FULL=1 build the pack is still there.
# Without speed-dreams-assets, remove every directory it installs, so the
# normal image keeps only the base data (one car, one track) and the rest
# comes from the game's Downloads screen.
if ! grep -q '^BR2_PACKAGE_SPEED_DREAMS_ASSETS=y' "$BR2_CONFIG"; then
	SD="$TARGET_DIR/usr/share/games/speed-dreams-2"
	grep -v '^#' "$BR2_EXTERNAL_RACESIM_PATH/package/speed-dreams-assets/assets.list" |
	while read -r type category directory revision url; do
		case $type in
			track) d="$SD/tracks/$category/$directory" ;;
			car) d="$SD/cars/models/$directory" ;;
			*) continue ;;
		esac
		# Only what the pack installed has a .revision file (the base data's
		# jarama and sc-cavallo-360 are not in the list, and have none).
		if [ -f "$d/.revision" ]; then rm -rf "$d"; fi
	done
	# And the track categories left empty (dirt, road, ...).
	find "$SD/tracks" -mindepth 1 -maxdepth 1 -type d -empty -delete
fi

# --- Read-only root: writable paths ---------------------------------------
mkdir -p "$TARGET_DIR/data"
ln -sfn /run/asound.conf "$TARGET_DIR/etc/asound.conf"
# Dropbear (development only) keeps its host keys on /data, generated once.
if grep -q '^BR2_PACKAGE_DROPBEAR=y' "$BR2_CONFIG"; then
	rm -rf "$TARGET_DIR/etc/dropbear"
	ln -sfn /data/dropbear "$TARGET_DIR/etc/dropbear"
	# Key login for the build machine's user (no password typed anywhere).
	key=$(ls "$HOME"/.ssh/id_ed25519.pub "$HOME"/.ssh/id_rsa.pub 2>/dev/null | head -1)
	if [ -n "$key" ]; then
		install -d -m 0700 "$TARGET_DIR/root/.ssh"
		install -m 0600 "$key" "$TARGET_DIR/root/.ssh/authorized_keys"
		echo "post-build.sh (rpi5): SSH key login for root from $key"
	fi
else
	# The target directory is incremental: drop a key, and the SSH server and
	# strace, a DEV=1 build left (build.sh reinstalls them for the next one).
	rm -f "$TARGET_DIR/root/.ssh/authorized_keys"
	rm -rf "$TARGET_DIR/etc/dropbear"
	rm -f "$TARGET_DIR/usr/sbin/dropbear" "$TARGET_DIR/usr/bin/dropbearkey" \
		"$TARGET_DIR/usr/bin/dropbearconvert" "$TARGET_DIR/usr/bin/dbclient" \
		"$TARGET_DIR/usr/bin/scp" "$TARGET_DIR/usr/bin/ssh" "$TARGET_DIR/usr/bin/strace" \
		"$TARGET_DIR/usr/bin/strace-log-merge"
fi

# --- inittab: ours, not Buildroot's ----------------------------------------
grep -q '^tty1::respawn:/usr/sbin/racesim-session$' "$TARGET_DIR/etc/inittab" \
	|| fail "inittab does not start racesim-session on tty1 (overlay not applied?)"
grep -q 'remount,rw' "$TARGET_DIR/etc/inittab" \
	&& fail "inittab remounts the root read-write; it must stay read-only"
[ -x "$TARGET_DIR/usr/sbin/racesim-session" ] || fail "no /usr/sbin/racesim-session"
[ -x "$TARGET_DIR/usr/sbin/racesim-wheel" ] || fail "no /usr/sbin/racesim-wheel (mdev runs it for input devices)"
[ -x "$TARGET_DIR/usr/sbin/racesim-defaults" ] && [ -f "$TARGET_DIR/usr/share/racesim/graphics-defaults.list" ] \
	|| fail "no /usr/sbin/racesim-defaults or its list (speed-dreams package)"
[ -x "$TARGET_DIR/usr/sbin/powerkeyd" ] || fail "no /usr/sbin/powerkeyd (racesim-tools)"
[ -x "$TARGET_DIR/sbin/mdev" ] || fail "no /sbin/mdev (BusyBox): hotplugged modules would never load"

# --- Speed Dreams -----------------------------------------------------------
[ -x "$TARGET_DIR/usr/games/speed-dreams-2" ] || [ -x "$TARGET_DIR/usr/bin/speed-dreams-2" ] \
	|| fail "speed-dreams-2 binary not installed"
[ -d "$TARGET_DIR/usr/share/games/speed-dreams-2" ] \
	|| fail "no Speed Dreams data in /usr/share/games/speed-dreams-2"

# --- Desktop OpenGL stack ---------------------------------------------------
# libOpenGL (libglvnd) + Mesa's EGL vendor library + the v3d driver + the vc4
# GBM/dri stub (kmsro: render on v3d, scan out on vc4).
for f in usr/lib/libOpenGL.so.0 usr/lib/libEGL.so.1 usr/lib/libEGL_mesa.so.0 usr/lib/libgbm.so.1; do
	[ -e "$TARGET_DIR/$f" ] || fail "$f missing: no desktop OpenGL over EGL"
done
ls "$TARGET_DIR"/usr/share/glvnd/egl_vendor.d/*mesa*.json >/dev/null 2>&1 \
	|| fail "no Mesa EGL vendor file in /usr/share/glvnd/egl_vendor.d: libEGL would find no driver"
for d in v3d vc4; do
	ls "$TARGET_DIR"/usr/lib/dri/${d}_dri.so >/dev/null 2>&1 \
		|| fail "/usr/lib/dri/${d}_dri.so missing (Mesa gallium $d, or the dril patch)"
done
# SDL2 must have been built with OpenGL support (external.mk), or the game
# would get a GLES 2 context it cannot use.
sdl=$(ls "$TARGET_DIR"/usr/lib/libSDL2-2.0.so.0* 2>/dev/null | head -1)
[ -n "$sdl" ] || fail "libSDL2 not installed"
grep -q 'SDL_VIDEO_OPENGL 1' "$STAGING_DIR/usr/include/SDL2/SDL_config.h" \
	|| fail "SDL2 built without SDL_VIDEO_OPENGL: KMSDRM cannot create a desktop GL context"
# Every gl*/glu* function the game and its modules import must be defined by
# something on the image. libOpenGL exports core GL only; the ARB/NV
# extension names the renderer calls come from libglarb (preloaded by
# racesim-session). A gap here is a dlopen or run-time failure on the board.
[ -e "$TARGET_DIR/usr/lib/libglarb.so" ] || fail "no /usr/lib/libglarb.so (racesim-tools)"
NM=$(ls "$HOST_DIR"/bin/*-linux-*-nm 2>/dev/null | head -1)
[ -x "$NM" ] || fail "no cross nm in $HOST_DIR/bin"
have=$(mktemp); need=$(mktemp)
for l in libOpenGL.so.0 libGLU.so.1 libEGL.so.1 libglarb.so; do
	[ -e "$TARGET_DIR/usr/lib/$l" ] || fail "/usr/lib/$l missing"
	"$NM" -D --defined-only "$TARGET_DIR/usr/lib/$l" | awk '{print $NF}'
done | sort -u > "$have"
find "$TARGET_DIR/usr" -path '*speed-dreams*' -type f \( -name '*.so*' -o -perm -u+x \) 2>/dev/null \
	| while read -r f; do
		[ "$(od -A n -c -N 4 "$f" | tr -d ' ')" = 177ELF ] || continue
		"$NM" -D --undefined-only "$f" | awk '{print $NF}'
	done | sed 's/@.*//' | grep -E '^gl(u)?[A-Z]' | sort -u > "$need"
[ -s "$need" ] || fail "found no GL imports in the Speed Dreams binaries (wrong install paths?)"
missing=$(comm -23 "$need" "$have")
rm -f "$have" "$need"
[ -z "$missing" ] || fail "GL functions the game imports that nothing on the image defines (add them to tools/glarb-stubs.S): $(echo $missing)"

# --- ELF alignment vs. the kernel's page size ---------------------------------
# A 16K-page kernel refuses (execve: EINVAL) any program whose LOAD segments
# are aligned to less than 16 KiB: the first board boot died with "No working
# init found" because the toolchain had been built for 4K pages (Buildroot
# bakes -z max-page-size into the toolchain wrapper; changing
# BR2_ARM64_PAGE_SIZE needs a clean rebuild). Check every ELF file.
pgsz=$(sed -n 's/^BR2_ARM64_PAGE_SIZE="\([0-9]*\)K"$/\1/p' "$BR2_CONFIG")
pgsz=$(( ${pgsz:-4} * 1024 ))
RE=$(ls "$HOST_DIR"/bin/*-linux-*-readelf 2>/dev/null | head -1)
[ -x "$RE" ] || fail "no cross readelf in $HOST_DIR/bin"
bad=$(find "$TARGET_DIR" -type f \( -perm -u+x -o -name '*.so*' \) 2>/dev/null | while read -r f; do
	[ "$(od -A n -c -N 4 "$f" 2>/dev/null | tr -d ' ')" = 177ELF ] || continue
	for a in $("$RE" -lW "$f" 2>/dev/null | awk '$1 == "LOAD" { print $NF }'); do
		if [ $((a)) -lt "$pgsz" ]; then echo "${f#$TARGET_DIR}"; break; fi
	done
done; true)
[ -z "$bad" ] || fail "ELF files aligned below the kernel's $((pgsz / 1024))K pages (clean rebuild needed): $(echo "$bad" | head -5 | tr '\n' ' ')"

# --- Boot partition -----------------------------------------------------------
for f in config.txt cmdline.txt overlays/vc4-kms-v3d-pi5.dtbo; do
	[ -s "$FW/$f" ] || fail "boot partition file missing: rpi-firmware/$f"
done
cfg="$FW/config.txt"
cmd="$FW/cmdline.txt"
grep -q '^dtoverlay=vc4-kms-v3d-pi5,cma-[0-9]' "$cfg" \
	|| fail "config.txt: no dtoverlay=vc4-kms-v3d-pi5 with a cma- size"
for o in $(sed -n 's/^dtoverlay=\([^,]*\).*/\1/p' "$cfg"); do
	[ -s "$FW/overlays/$o.dtbo" ] || fail "config.txt loads $o, but overlays/$o.dtbo is not on p1"
done
k=$(sed -n 's/^kernel=//p' "$cfg")
[ -n "$k" ] && [ -s "$BINARIES_DIR/$k" ] || fail "config.txt kernel=$k is not in $BINARIES_DIR"
[ -s "$GENIMAGE" ] || fail "no genimage.cfg in BR2_ROOTFS_POST_SCRIPT_ARGS"
grep -q "\"$k\"" "$GENIMAGE" || fail "config.txt boots $k, but $GENIMAGE does not put it on p1"
case "$k" in *.gz)
	[ "$(od -A n -t x1 -N 2 "$BINARIES_DIR/$k" | tr -d ' ')" = 1f8b ] || fail "$k is not gzip" ;;
esac
for d in bcm2712-rpi-5-b.dtb bcm2712d0-rpi-5-b.dtb; do
	[ -s "$BINARIES_DIR/$d" ] || fail "$d not built (2 GB boards need the D0 one)"
	grep -q "\"$d\"" "$GENIMAGE" || fail "$GENIMAGE does not put $d on p1"
done
[ "$(grep -c . "$cmd")" -eq 1 ] || fail "cmdline.txt must be a single line"
grep -q 'root=/dev/mmcblk0p2 ' "$cmd" || fail "cmdline.txt does not boot root=/dev/mmcblk0p2"
grep -qw ro "$cmd" || fail "cmdline.txt must mount the root read-only (ro)"

# --- Kernel config fragments honoured -----------------------------------------
# Kconfig overrides a request it cannot satisfy WITHOUT an error (=y quietly
# becomes =m under a modular parent). Check the last value of every symbol.
frags=$(sed -n 's/^BR2_LINUX_KERNEL_CONFIG_FRAGMENT_FILES="\(.*\)"$/\1/p' "$BR2_CONFIG" \
	| sed "s#\$(BR2_EXTERNAL_RACESIM_PATH)#$BR2_EXTERNAL_RACESIM_PATH#g")
kcfg="$BUILD_DIR/linux-custom/.config"
[ -f "$kcfg" ] || fail "kernel .config not found ($kcfg)"
bad=0
for l in $(cat $frags | grep -E '^CONFIG_[A-Z0-9_]+=' \
		| awk -F= '{ if (!($1 in v)) o[++n] = $1; v[$1] = $0 } END { for (i = 1; i <= n; i++) print v[o[i]] }'); do
	grep -qxF "$l" "$kcfg" || {
		echo "  wanted $l, got: $(grep "^${l%%=*}=" "$kcfg" || echo '<unset>')" >&2
		bad=1
	}
done
for l in $(cat $frags | sed -n 's/^# \(CONFIG_[A-Z0-9_]*\) is not set$/\1/p'); do
	grep -q "^$l=[ym]" "$kcfg" && { echo "  wanted $l unset, got: $(grep "^$l=" "$kcfg")" >&2; bad=1; }
done
[ "$bad" -eq 0 ] || fail "kernel config fragment not honoured (see above)"

echo "post-build.sh (rpi5): init scripts, GL stack, boot partition and kernel config OK"
