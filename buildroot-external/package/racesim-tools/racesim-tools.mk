################################################################################
#
# racesim-tools
#
################################################################################

# Built from this repository's tools/ directory. buildroot-external/ and
# tools/ must stay siblings. SITE_METHOD=local is NOT re-synced by a plain
# "make": scripts/build.sh dircleans this package before every full build.
RACESIM_TOOLS_VERSION = 1.0
RACESIM_TOOLS_SITE = $(BR2_EXTERNAL_RACESIM_PATH)/../tools
RACESIM_TOOLS_SITE_METHOD = local
RACESIM_TOOLS_LICENSE = GPL-2.0+
RACESIM_TOOLS_DEPENDENCIES = libglvnd

define RACESIM_TOOLS_BUILD_CMDS
	$(TARGET_CC) $(TARGET_CFLAGS) $(TARGET_LDFLAGS) -Wall -Wextra -O2 \
		-o $(@D)/powerkeyd $(@D)/powerkeyd.c
	$(TARGET_CC) $(TARGET_CFLAGS) $(TARGET_LDFLAGS) -Wall -Wextra -O2 \
		-shared -fPIC -Wl,-soname,libglarb.so -o $(@D)/libglarb.so \
		$(@D)/glarb.c $(@D)/glarb-stubs.S -lEGL
endef

define RACESIM_TOOLS_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(@D)/powerkeyd $(TARGET_DIR)/usr/sbin/powerkeyd
	$(INSTALL) -D -m 0755 $(@D)/libglarb.so $(TARGET_DIR)/usr/lib/libglarb.so
endef

$(eval $(generic-package))
