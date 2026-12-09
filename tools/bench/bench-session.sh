#!/bin/sh
# bench-session.sh -- stands in for /usr/sbin/racesim-session while
# benchmarking (bind-mounted over it by bench.sh setup; a reboot undoes it).
# Idle (the display free) until /run/racesim/bench.args appears; then runs the
# game once with those arguments and the variables in /run/racesim/bench.env.

export HOME=/data/home
export XDG_CONFIG_HOME=/data/home/.config
export XDG_DATA_HOME=/data/home/.local/share
export XDG_CACHE_HOME=/data/cache
export XDG_RUNTIME_DIR=/run/racesim
export SDL_VIDEODRIVER=kmsdrm
export SDL_VIDEO_GL_DRIVER=libOpenGL.so.0
export MESA_SHADER_CACHE_DIR=/data/cache/mesa
export MESA_SHADER_CACHE_MAX_SIZE=256M
export SDL_JOYSTICK_DISABLE_UDEV=1
export SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS=1
export ALSOFT_CONF=/etc/openal/alsoft.conf
mkdir -p "$XDG_RUNTIME_DIR"; chmod 0700 "$XDG_RUNTIME_DIR"
printf '\033[?25l\033[2J' > /dev/tty1 2>/dev/null

ARGS=$XDG_RUNTIME_DIR/bench.args
if [ ! -f "$ARGS" ]; then
	sleep 1
	exit 0
fi
args=$(cat "$ARGS")
rm -f "$ARGS" "$XDG_RUNTIME_DIR/bench.done"
[ -f "$XDG_RUNTIME_DIR/bench.env" ] && . "$XDG_RUNTIME_DIR/bench.env"
# The game's output goes through a pipe: a write to the SD card can wait
# a second or more for the ext4 journal, and the game must not (see
# racesim-session).
{ LD_PRELOAD=/usr/lib/libglarb.so /usr/games/speed-dreams-2 $args 2>&1
  echo $? > "$XDG_RUNTIME_DIR/bench.rc"; } | cat > /data/bench/game.log
mv -f "$XDG_RUNTIME_DIR/bench.rc" "$XDG_RUNTIME_DIR/bench.done"
exit 0
