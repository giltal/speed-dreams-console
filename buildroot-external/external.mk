#
# RACESIM BR2_EXTERNAL: package makefiles, plus the few adjustments this
# image needs to Buildroot's own packages (kept here, in one place, rather
# than as patches to the Buildroot tree).
#
include $(sort $(wildcard $(BR2_EXTERNAL_RACESIM_PATH)/package/*/*.mk))

# --- Desktop OpenGL without X11 ---------------------------------------------
# Speed Dreams renders with desktop OpenGL (legacy/compatibility profile), not
# OpenGL ES. The image has no X11 and no Wayland: the game opens the display
# through SDL2's KMSDRM driver, which creates an EGL context on a GBM surface
# and binds EGL_OPENGL_API. The GL entry points come from libglvnd's
# libOpenGL.so.0 (built without GLX), dispatched to Mesa's v3d driver.
#
# Two things in Buildroot assume "desktop GL means GLX/X11" and are undone here:
#
# 1. mesa3d.mk deletes $(STAGING_DIR)/usr/include/GL after installing unless
#    GLX is enabled -- which also deletes the GL/gl.h, GL/glext.h and
#    GL/glcorearb.h libglvnd installed just before (mesa3d depends on it).
#    Put them back from libglvnd's source tree. This hook is appended after
#    mesa3d's own, so it runs after the removal.
ifeq ($(BR2_PACKAGE_LIBGLVND)$(BR2_PACKAGE_MESA3D_OPENGL_EGL),yy)
define RACESIM_RESTORE_GL_HEADERS
	$(INSTALL) -d $(STAGING_DIR)/usr/include/GL
	$(INSTALL) -m 0644 $(LIBGLVND_DIR)/include/GL/gl.h \
		$(LIBGLVND_DIR)/include/GL/glext.h \
		$(LIBGLVND_DIR)/include/GL/glcorearb.h \
		$(STAGING_DIR)/usr/include/GL/
endef
MESA3D_POST_INSTALL_STAGING_HOOKS += RACESIM_RESTORE_GL_HEADERS
endif

# 2. BR2_PACKAGE_SDL2_OPENGL means "OpenGL through GLX" and requires X.org.
#    SDL2 2.32's configure only needs GL/gl.h + GL/glext.h to enable its
#    OpenGL support (SDL_VIDEO_OPENGL), which is what lets the KMSDRM driver
#    create a desktop GL context over EGL. Without it SDL silently falls back
#    to GLES 2.0 and Speed Dreams cannot start.
#    The X11 video driver stays disabled, so no GLX code is compiled.
ifeq ($(BR2_PACKAGE_RACESIM_SDL2_DESKTOP_GL),y)
SDL2_DEPENDENCIES += mesa3d libglvnd
SDL2_CONF_OPTS += --enable-video-opengl
endif

# --- cJSON's CMake package files ----------------------------------------------
# cJSON 1.7.x installs cjson.cmake / cjson-release.cmake with the absolute
# install prefix (/usr) baked in, so a cross build that finds them (Speed
# Dreams' FindcJSON tries CONFIG mode first) points at the build host's
# /usr/lib/libcjson.so and stops. Make the prefix relative to the file's own
# location in the staging tree, as CMake-generated files normally are.
ifeq ($(BR2_PACKAGE_CJSON),y)
define RACESIM_CJSON_RELATIVE_CMAKE
	$(SED) 's|^set(_IMPORT_PREFIX "/usr")$$|get_filename_component(_IMPORT_PREFIX "$${CMAKE_CURRENT_LIST_DIR}/../../.." ABSOLUTE)|' \
		$(STAGING_DIR)/usr/lib/cmake/cJSON/cjson.cmake
	$(SED) 's|"/usr/|"$${_IMPORT_PREFIX}/|g' \
		$(STAGING_DIR)/usr/lib/cmake/cJSON/cjson.cmake \
		$(STAGING_DIR)/usr/lib/cmake/cJSON/cjson-release.cmake
	$(SED) 's|"/usr/include"|"$${CMAKE_CURRENT_LIST_DIR}/../../../include"|' \
		$(STAGING_DIR)/usr/lib/cmake/cJSON/cJSONConfig.cmake
endef
CJSON_POST_INSTALL_STAGING_HOOKS += RACESIM_CJSON_RELATIVE_CMAKE
endif
