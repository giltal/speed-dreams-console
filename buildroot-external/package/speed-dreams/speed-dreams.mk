################################################################################
#
# speed-dreams
#
################################################################################

# Speed Dreams 2.4.2 (2025-05-29) with the console's changes.
#
# Sources:
#   - code: the console fork, github.com/giltal/speed-dreams, branch racesim
#     = upstream tag v2.4.2 (forge.a-lec.org/speed-dreams/speed-dreams-code)
#     plus one commit per change, and the console's menu screens in
#     racesim/data/menu/. Pinned to a commit: to update, commit and push in
#     the fork, then set SPEED_DREAMS_VERSION to the new hash and replace
#     the tarball's line in speed-dreams.hash.
#     To build from a local checkout of the fork instead, see local.mk.example
#     at the top of this project (OVERRIDE_SRCDIR).
#     A tarball carries no submodules, so the two submodules come from
#     elsewhere:
#   - freesolid: upstream FreeSOLID 2.1.2 from SourceForge, built with our
#     own CMakeLists (freesolid-CMakeLists.txt, see there why).
#   - speed-dreams-data: the official base-assets package for 2.4.2 from
#     speed-dreams.net ("Base assets (all architectures)", a .deb, 108 MB:
#     cars, tracks, robots' data, menus). Installed as-is, then the console's
#     menu screens over it.
SPEED_DREAMS_VERSION = 4e9614399d66a253f8f3f98709aee5c57a350112
SPEED_DREAMS_SITE = $(call github,giltal,speed-dreams,$(SPEED_DREAMS_VERSION))
SPEED_DREAMS_FREESOLID = FreeSOLID-2.1.2.zip
SPEED_DREAMS_DATA_DEB = 796b5cc8e16a970f595b1b23c9e9dc2b
SPEED_DREAMS_EXTRA_DOWNLOADS = \
	https://downloads.sourceforge.net/project/freesolid/$(SPEED_DREAMS_FREESOLID) \
	https://files.speed-dreams.net/public/$(SPEED_DREAMS_DATA_DEB)
SPEED_DREAMS_LICENSE = GPL-2.0+ (code), LGPL-2.0+ (FreeSOLID), various free licences (data: GPL, Free Art, CC)
SPEED_DREAMS_LICENSE_FILES = LICENSE
SPEED_DREAMS_SUPPORTS_IN_SOURCE_BUILD = NO

SPEED_DREAMS_DEPENDENCIES = \
	host-pkgconf libglvnd mesa3d glu plib sdl2 sdl2_mixer openal \
	libpng jpeg zlib libcurl expat enet cjson minizip-zlib rhash

define SPEED_DREAMS_EXTRACT_FREESOLID
	rm -rf $(@D)/freesolid $(@D)/FreeSOLID-2.1.2
	cd $(@D) && unzip -q $(SPEED_DREAMS_DL_DIR)/$(SPEED_DREAMS_FREESOLID)
	mv $(@D)/FreeSOLID-2.1.2 $(@D)/freesolid
	$(INSTALL) -m 0644 $(SPEED_DREAMS_PKGDIR)/freesolid-CMakeLists.txt \
		$(@D)/freesolid/CMakeLists.txt
endef
SPEED_DREAMS_POST_EXTRACT_HOOKS += SPEED_DREAMS_EXTRACT_FREESOLID
# A local checkout (OVERRIDE_SRCDIR) is rsync'ed, not extracted.
SPEED_DREAMS_POST_RSYNC_HOOKS += SPEED_DREAMS_EXTRACT_FREESOLID

# Desktop OpenGL without GLX: FindOpenGL is pointed at libglvnd's libOpenGL
# and Mesa's GLU explicitly ("LEGACY" = one library holding all of GL).
#
# The ARB entry points the game calls directly (GL_GLEXT_PROTOTYPES) are
# mapped to their core names, which libOpenGL certainly exports; the
# multitexture ones are core since GL 1.3, and the GPU programs ones are only
# used by optional effects behind extension checks.
#
# -lEGL: plib's ssg asks EGL whether a context is current
# (package/plib/0002), and plib is linked statically into these modules.
SPEED_DREAMS_GL_ALIASES = \
	-DglActiveTextureARB=glActiveTexture \
	-DglClientActiveTextureARB=glClientActiveTexture \
	-DglMultiTexCoord2fARB=glMultiTexCoord2f \
	-DglMultiTexCoord2fvARB=glMultiTexCoord2fv

SPEED_DREAMS_CONF_OPTS = \
	-DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
	-DCMAKE_BUILD_TYPE=Release \
	-DSD_ASSUME_DATADIR=ON \
	-DOPTION_OFFICIAL_ONLY=ON \
	-DOPTION_OSGGRAPH=OFF \
	-DOPTION_TRACKEDITOR=OFF \
	-DOPTION_XRANDR=OFF \
	-DOpenGL_GL_PREFERENCE=LEGACY \
	-DOPENGL_gl_LIBRARY=$(STAGING_DIR)/usr/lib/libOpenGL.so \
	-DOPENGL_glu_LIBRARY=$(STAGING_DIR)/usr/lib/libGLU.so \
	-DOPENGL_INCLUDE_DIR=$(STAGING_DIR)/usr/include \
	-DCMAKE_CXX_FLAGS="$(TARGET_CXXFLAGS) $(SPEED_DREAMS_GL_ALIASES)" \
	-DCMAKE_C_FLAGS="$(TARGET_CFLAGS) $(SPEED_DREAMS_GL_ALIASES)" \
	-DCMAKE_SHARED_LINKER_FLAGS="-lEGL" \
	-DCMAKE_MODULE_LINKER_FLAGS="-lEGL" \
	-DCMAKE_EXE_LINKER_FLAGS="-lEGL"

# The base data, from the official .deb (ar archive: data.tar.gz holds
# ./usr/share/games/speed-dreams-2). Copied over what the code's own install
# put there (robots' data), file by file; same release, so no conflicts.
define SPEED_DREAMS_INSTALL_DATA
	rm -rf $(@D)/sd-data
	mkdir -p $(@D)/sd-data
	cd $(@D)/sd-data && $(HOSTAR) x $(SPEED_DREAMS_DL_DIR)/$(SPEED_DREAMS_DATA_DEB) data.tar.gz
	$(TAR) -xzf $(@D)/sd-data/data.tar.gz -C $(@D)/sd-data ./usr/share/games/speed-dreams-2
	mkdir -p $(TARGET_DIR)/usr/share/games/speed-dreams-2
	cp -a $(@D)/sd-data/usr/share/games/speed-dreams-2/. $(TARGET_DIR)/usr/share/games/speed-dreams-2/
	rm -rf $(@D)/sd-data
endef
SPEED_DREAMS_POST_INSTALL_TARGET_HOOKS += SPEED_DREAMS_INSTALL_DATA

# Player 1 drives with a game pad by default, and force feedback is stronger
# (human-gamepad-defaults.sed).
# After the data hook: the human driver's preferences come from the code's
# install or the .deb, whichever is copied last. Fails if the file no longer
# has player 1's mouse defaults to replace (a new Speed Dreams release).
define SPEED_DREAMS_GAMEPAD_DEFAULTS
	F=$(TARGET_DIR)/usr/share/games/speed-dreams-2/drivers/human/preferences.xml; \
	sed -i -f $(SPEED_DREAMS_PKGDIR)/human-gamepad-defaults.sed $$F && \
	grep -q '"control" in="mouse,joystick" val="joystick"' $$F && \
	grep -q '"throttle" val="AXIS5-0"' $$F && \
	grep -q '"multiplier" unit="" val="250"' $$F
endef
SPEED_DREAMS_POST_INSTALL_TARGET_HOOKS += SPEED_DREAMS_GAMEPAD_DEFAULTS

# The console's graphics defaults (graphics-defaults.list: smoke, skid marks,
# anisotropic filtering, the sky dome; docs/performance.md), set in the
# installed defaults by racesim-defaults, which fails if a setting is no
# longer there to change. After the data hook. The script and the list are
# installed too: racesim-session runs "racesim-defaults upgrade" at each
# start, so a card updated to a new image gets new defaults in the settings
# it already has, where the player left the old value.
define SPEED_DREAMS_GRAPHICS_DEFAULTS
	RACESIM_DEFAULTS_LIST=$(SPEED_DREAMS_PKGDIR)/graphics-defaults.list \
		sh $(SPEED_DREAMS_PKGDIR)/racesim-defaults shipped \
		$(TARGET_DIR)/usr/share/games/speed-dreams-2/config
	$(INSTALL) -D -m 0755 $(SPEED_DREAMS_PKGDIR)/racesim-defaults \
		$(TARGET_DIR)/usr/sbin/racesim-defaults
	$(INSTALL) -D -m 0644 $(SPEED_DREAMS_PKGDIR)/graphics-defaults.list \
		$(TARGET_DIR)/usr/share/racesim/graphics-defaults.list
endef
SPEED_DREAMS_POST_INSTALL_TARGET_HOOKS += SPEED_DREAMS_GRAPHICS_DEFAULTS

# The console's menu screens (the fork's racesim/data/menu/): the one-screen
# race menu, the player profiles, the on-screen keyboard, and the main, exit
# and race-stop menus (over the .deb's ones). After the data hook.
define SPEED_DREAMS_INSTALL_MENUS
	$(INSTALL) -m 0644 $(@D)/racesim/data/menu/*.xml \
		$(TARGET_DIR)/usr/share/games/speed-dreams-2/data/menu/
endef
SPEED_DREAMS_POST_INSTALL_TARGET_HOOKS += SPEED_DREAMS_INSTALL_MENUS

$(eval $(cmake-package))
