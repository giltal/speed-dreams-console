#!/bin/bash
#
# Build the Speed Dreams Console image in WSL.
#
#   BOARD=<name> picks the board (default rpi5): configs/<name>_racesim_defconfig,
#   board/<name>/, firmware/<name>/. Each board other than rpi5 builds in its
#   own output directory, ~/rpi5sim/output-<name>.
#
#   wsl bash /mnt/c/RaspberryPI_Projects/RPI5_RaceSimulator/scripts/build.sh              # full image
#   wsl bash /mnt/c/RaspberryPI_Projects/RPI5_RaceSimulator/scripts/build.sh defconfig    # (re)apply defconfig only
#   wsl bash /mnt/c/RaspberryPI_Projects/RPI5_RaceSimulator/scripts/build.sh speed-dreams-rebuild
#   DEV=1 wsl bash .../build.sh          # + SSH (board/<board>/dev.fragment)
#   FULL=1 wsl bash .../build.sh         # + every car and track (board/<board>/full.fragment)
#
# Layout (same conventions as RetroArch-PI):
#   ~/rpi5sim/buildroot   Buildroot 2026.02.3, cloned from ~/bpi/buildroot
#   ~/rpi5sim/output      out-of-tree build (O=); not relocatable, never rename
#   ~/bpi/dl              download cache, SHARED with RetroArch-PI on purpose
#
# Result: <output>/images/sdcard.img, copied (xz) to firmware/<board>/.
set -eo pipefail

PROJ=$(cd "$(dirname "$0")/.." && pwd)
WORK=~/rpi5sim
BR=$WORK/buildroot
BOARD=${BOARD:-rpi5}
# rpi5 keeps the original output directory (Buildroot's is not relocatable).
OUT=$WORK/output$([ "$BOARD" = rpi5 ] || echo "-$BOARD")
DEFCONFIG=${BOARD}_racesim_defconfig
[ -f "$PROJ/buildroot-external/configs/$DEFCONFIG" ] 	|| { echo "build.sh: no configs/$DEFCONFIG for BOARD=$BOARD" >&2; exit 1; }
export BR2_DL_DIR=~/bpi/dl
# Keep Buildroot's setlocalversion from running "git update-index" over the
# project on /mnt/c (minutes, and an index.lock fight with Windows git).
export GIT_CEILING_DIRECTORIES="$PROJ"
LOG=$WORK/build.log
mkdir -p "$WORK"

if [ ! -d "$BR" ]; then
	echo "build.sh: cloning Buildroot 2026.02.3 into $BR"
	git clone -q --branch 2026.02.3 ~/bpi/buildroot "$BR" 2>/dev/null \
		|| git clone -q --depth 1 --branch 2026.02.3 https://gitlab.com/buildroot.org/buildroot.git "$BR"
fi
cd "$BR"

apply_defconfig() {
	make BR2_EXTERNAL="$PROJ/buildroot-external" O="$OUT" "$DEFCONFIG"
	if [ "${DEV:-0}" = 1 ]; then
		echo "build.sh: DEV=1 -- merging board/$BOARD/dev.fragment"
		cat "$PROJ/buildroot-external/board/$BOARD/dev.fragment" >> "$OUT/.config"
		make O="$OUT" olddefconfig
	fi
	if [ "${FULL:-0}" = 1 ]; then
		echo "build.sh: FULL=1 -- merging board/$BOARD/full.fragment"
		cat "$PROJ/buildroot-external/board/$BOARD/full.fragment" >> "$OUT/.config"
		make O="$OUT" olddefconfig
	fi
	# Kconfig drops symbols whose dependencies are unmet WITHOUT an error.
	# Every line of the defconfig must be in .config.
	missing=0
	while IFS= read -r l; do
		case "$l" in ''|'#'*) continue ;; esac
		# A fragment may override a defconfig value (FULL=1: the root size).
		grep -q "^${l%%=*}=" "$PROJ/buildroot-external/board/$BOARD/full.fragment" 			&& [ "${FULL:-0}" = 1 ] && continue
		grep -qxF "$l" "$OUT/.config" || { echo "build.sh: defconfig line not in .config: $l" >&2; missing=1; }
	done < <(grep -v '^#' "$PROJ/buildroot-external/configs/$DEFCONFIG")
	[ "$missing" -eq 0 ] || { echo "build.sh: fix the defconfig (unmet dependencies)" >&2; exit 1; }
}

# local.mk (not in git; see local.mk.example): build packages from local
# checkouts, e.g. the game from the fork you are editing. Buildroot reads it
# from the output directory.
mkdir -p "$OUT"
if [ -f "$PROJ/local.mk" ]; then
	cp "$PROJ/local.mk" "$OUT/local.mk"
else
	rm -f "$OUT/local.mk"
fi

# The image flavour of the last applied config (normal / dev, -full):
# switching flavour must re-apply the defconfig, or a normal build after a
# DEV=1 one would still carry SSH.
MODE=$([ "${DEV:-0}" = 1 ] && echo dev || echo normal)
[ "${FULL:-0}" = 1 ] && MODE=$MODE-full
if [ ! -f "$OUT/.config" ] || [ "${1:-}" = "defconfig" ] \
	|| [ "$(cat "$OUT/.racesim-mode" 2>/dev/null)" != "$MODE" ]; then
	apply_defconfig
	echo "$MODE" > "$OUT/.racesim-mode"
	[ "${1:-}" = "defconfig" ] && exit 0
fi

# One package at a time, BR2_JLEVEL jobs inside each: a top-level -j let
# several C++ packages compile at once and the OOM killer fired on
# RetroArch-PI (WSL has 15 GB).
JLEVEL=${JLEVEL:-$(nproc)}

# Local packages (tools/) and the firmware's config.txt/cmdline.txt are not
# re-synced by a plain make: clean them so edits always reach the image.
if [ $# -eq 0 ]; then
	make O="$OUT" racesim-tools-dirclean rpi-firmware-dirclean >/dev/null
	# post-build.sh deletes init scripts the normal image does not run
	# (S50dropbear). Buildroot does not reinstall a package it has already
	# built, so put it back for the development image.
	case $MODE in dev*)
		make O="$OUT" dropbear-reinstall strace-reinstall >/dev/null ;;
	esac
fi

echo "build.sh: $(date '+%F %T') make ${*:-all} BR2_JLEVEL=$JLEVEL (log: $LOG)"
start=$(date +%s)
if make O="$OUT" BR2_JLEVEL="$JLEVEL" "$@" > "$LOG" 2>&1; then
	echo "build.sh: OK after $(( ($(date +%s) - start) / 60 )) min"
else
	echo "build.sh: FAILED after $(( ($(date +%s) - start) / 60 )) min -- tail of $LOG:"
	tail -40 "$LOG"
	exit 1
fi

if [ $# -eq 0 ]; then
	F="$PROJ/firmware/$BOARD"
	I="$OUT/images/sdcard.img"
	N=sdcard$(case $MODE in dev*) echo -dev ;; esac)$(case $MODE in *-full) echo -full ;; esac)
	mkdir -p "$F"
	echo "build.sh: compressing $N.img ($(du -h --apparent-size "$I" | cut -f1))"
	xz -T0 -3 -c "$I" > "$F/$N.img.xz.tmp" && mv "$F/$N.img.xz.tmp" "$F/$N.img.xz"
	md5sum < "$I" | sed "s|-\$|$N.img|" | tee "$F/$N.img.md5"
	ls -la "$F"
fi
