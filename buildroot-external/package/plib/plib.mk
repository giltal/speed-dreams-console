################################################################################
#
# plib
#
################################################################################

# The original 1.8.5 release, as the webOS port of Speed Dreams uses. Speed
# Dreams' own fork (forge.a-lec.org/speed-dreams/plib, v1.8.5-sd3) carries
# small fixes on top; switch to it once that forge is reachable again.
PLIB_VERSION = 1.8.5
PLIB_SITE = https://plib.sourceforge.net/dist
PLIB_LICENSE = LGPL-2.0+
PLIB_LICENSE_FILES = COPYING
# Static libraries only: nothing to install on the target.
PLIB_INSTALL_STAGING = YES
PLIB_INSTALL_TARGET = NO
# 0001 edits configure.in.
PLIB_AUTORECONF = YES
PLIB_DEPENDENCIES = libglvnd mesa3d

# -fPIC: the static libraries are linked into Speed Dreams' shared modules
# (ssggraph.so, snddefault.so, ...). AArch64 refuses non-PIC code there.
PLIB_CONF_ENV = \
	CFLAGS="$(TARGET_CFLAGS) -fPIC" \
	CXXFLAGS="$(TARGET_CXXFLAGS) -fPIC"

# js (Linux joystick API, no X11): Speed Dreams does not use it (input goes
# through SDL2), but its FindPLIB.cmake requires libplibjs to exist.
PLIB_CONF_OPTS = \
	--enable-ul --enable-sg --enable-sl --enable-ssg --enable-ssgaux \
	--enable-js \
	--disable-pw --disable-pui --disable-puaux --disable-fnt \
	--disable-psl --disable-net

$(eval $(autotools-package))
