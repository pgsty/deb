# Select the recipe targets, including PG19 on older postgresql-common.
export PG_SUPPORTED_VERSIONS ?= $(shell cat debian/pgversions)

all: setup build move

# Original upstream: https://github.com/pgsql-io/multicorn2
# Matching source tree (archive root differs):
# https://github.com/ShaheedHaque/multicorn2/archive/91d26f01a3ab6da47770fe1a530d184e7ebe11ee.tar.gz
TARBALL := multicorn2-3.2.tar.gz
SOURCE_TARBALL ?= ../SOURCES/$(TARBALL)
SOURCE_PATCH := patches/multicorn2-3.2-debian-build.patch
BUILD_DIR := build
PKG_OUTPUT_DIR ?= $(HOME)/ext/pkg

check-src:
	@test -f "$(SOURCE_TARBALL)" || (echo "missing $(SOURCE_TARBALL), run pig build get first; if needed, copy $(TARBALL) into ../SOURCES"; exit 1)

check-patches:
	@test -f "$(SOURCE_PATCH)" || (echo "missing $(SOURCE_PATCH), keep patch name aligned with $(TARBALL)"; exit 1)

setup: check-src check-patches
	rm -rf $(BUILD_DIR); mkdir -p $(BUILD_DIR)
	tar -C $(BUILD_DIR) --strip-components=1 -xf "$(SOURCE_TARBALL)"
	patch -d $(BUILD_DIR) -p1 --forward -f < "$(SOURCE_PATCH)"
	rm -rf $(BUILD_DIR)/debian; cp -r debian $(BUILD_DIR)/debian
	cd $(BUILD_DIR) && pg_buildext updatecontrol
	OS_CODENAME=$$(lsb_release -sc); \
	sed -i "1s/PGSTY)/PGSTY~$${OS_CODENAME})/" $(BUILD_DIR)/debian/changelog

build:
	cd $(BUILD_DIR) && pg_buildext updatecontrol
	cd $(BUILD_DIR) && dpkg-buildpackage -b -us -uc

move:
	mkdir -p "$(PKG_OUTPUT_DIR)" && cp *.deb "$(PKG_OUTPUT_DIR)" && find . -maxdepth 1 -type f -name "*.ddeb" -exec cp {} "$(PKG_OUTPUT_DIR)" \;

clean:
	rm -rf $(BUILD_DIR) *.buildinfo *.changes *.ddeb *.deb

.PHONY: all setup build move clean check-src check-patches
