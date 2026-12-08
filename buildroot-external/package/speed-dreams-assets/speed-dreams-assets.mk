################################################################################
#
# speed-dreams-assets
#
################################################################################

# Every extra car and track of Speed Dreams 2.4, as the game's Downloads
# screen offers them (https://www.speed-dreams.net/assets.json): one zip each,
# on files.speed-dreams.net or, for a few tracks, their authors' releases on
# codeberg.org. The base data (package speed-dreams) holds one car and one
# track only.
#
# assets.list and the .hash are generated from the catalogue by
# scripts/update-sd-assets.py (assets.json here is the copy they came from).
#
# Installed as the Downloads screen would install them (mainscreens/
# downloadsmenu.cpp and unzip.cpp), but in the read-only data directory
# instead of the user's: only the zip's <directory>/ entries, in
# tracks/<category>/<directory> or cars/models/<directory>, with the
# .revision file the game reads to know the version installed.
SPEED_DREAMS_ASSETS_VERSION = 2.4
SPEED_DREAMS_ASSETS_SOURCE =
SPEED_DREAMS_ASSETS_LIST = $(SPEED_DREAMS_ASSETS_PKGDIR)/assets.list
SPEED_DREAMS_ASSETS_EXTRA_DOWNLOADS = \
	$(shell sed -n 's/^\(track\|car\) .* \(https:[^ ]*\)$$/\2/p' \
		$(BR2_EXTERNAL_RACESIM_PATH)/package/speed-dreams-assets/assets.list)
SPEED_DREAMS_ASSETS_LICENSE = various free licences (GPL, Free Art License, CC), per asset: see assets.json
# After the game: its data directory, and the car categories.
SPEED_DREAMS_ASSETS_DEPENDENCIES = speed-dreams

SPEED_DREAMS_ASSETS_DATADIR = $(TARGET_DIR)/usr/share/games/speed-dreams-2

define SPEED_DREAMS_ASSETS_INSTALL_TARGET_CMDS
	set -e; \
	grep -v '^#' $(SPEED_DREAMS_ASSETS_LIST) | \
	while read type category directory revision url; do \
		case $$type in \
			track) dest=$(SPEED_DREAMS_ASSETS_DATADIR)/tracks/$$category ;; \
			car) dest=$(SPEED_DREAMS_ASSETS_DATADIR)/cars/models ;; \
			*) echo "assets.list: bad type $$type"; exit 1 ;; \
		esac; \
		rm -rf $(@D)/unzip; mkdir -p $(@D)/unzip; \
		unzip -q $(SPEED_DREAMS_ASSETS_DL_DIR)/$${url##*/} "$$directory/*" -d $(@D)/unzip; \
		if [ ! -d $(@D)/unzip/$$directory ]; then \
			echo "speed-dreams-assets: $${url##*/} has no $$directory/"; exit 1; \
		fi; \
		mkdir -p $$dest; rm -rf $$dest/$$directory; \
		mv $(@D)/unzip/$$directory $$dest/; \
		echo $$revision > $$dest/$$directory/.revision; \
		chmod -R u=rwX,go=rX $$dest/$$directory; \
	done; \
	rm -rf $(@D)/unzip
endef

$(eval $(generic-package))
