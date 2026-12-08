################################################################################
#
# glu
#
################################################################################

# Buildroot's package/libglu, except gl_provider=glvnd: link libOpenGL
# (pkg-config "opengl") instead of a GLX libGL (pkg-config "gl").
GLU_VERSION = 9.0.3
GLU_SITE = https://mesa.freedesktop.org/archive/glu
GLU_SOURCE = glu-$(GLU_VERSION).tar.xz
GLU_LICENSE = SGI-B-2.0
GLU_LICENSE_FILES = include/GL/glu.h
GLU_INSTALL_STAGING = YES
GLU_DEPENDENCIES = libglvnd mesa3d host-pkgconf
GLU_CONF_OPTS = -Dgl_provider=glvnd

$(eval $(meson-package))
