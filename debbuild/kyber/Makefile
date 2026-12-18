# The job verifier passes PG_VERSIONS, while pg_buildext reads PG_SUPPORTED_VERSIONS.
export PG_SUPPORTED_VERSIONS := $(or $(PG_VERSIONS),$(PG_SUPPORTED_VERSIONS),$(shell cat debian/pgversions))

all: move

# https://github.com/reylosql/kyber/archive/refs/tags/v0.2.0.tar.gz
# SHA256: adabe838f9b7d2b90438ff46cad77725df954e4908eff363d41826cf1dc297a8
TARBALL := kyber-0.2.0.tar.gz
SOURCE_TARBALL ?= ../SOURCES/$(TARBALL)
BUILD_DIR := build
PKG_OUTPUT_DIR ?= $(HOME)/ext/pkg

check-src:
	@test -f "$(SOURCE_TARBALL)" || { echo "missing $(SOURCE_TARBALL), run pig build get $(TARBALL) first"; exit 1; }

setup: check-src
	rm -rf $(BUILD_DIR)
	mkdir -p $(BUILD_DIR)
	tar -C $(BUILD_DIR) --strip-components=2 -xf "$(SOURCE_TARBALL)" $(TARBALL:.tar.gz=)/extension
	cp -r debian $(BUILD_DIR)/
	set -eu; . /etc/os-release; test -n "$$VERSION_CODENAME"; \
		sed -i "1s/PGSTY)/PGSTY~$$VERSION_CODENAME)/" $(BUILD_DIR)/debian/changelog

build: setup
	cd $(BUILD_DIR) && pg_buildext updatecontrol
	cd $(BUILD_DIR) && dpkg-buildpackage -b -us -uc

move: build
	mkdir -p "$(PKG_OUTPUT_DIR)"
	set -e; versions=$$(cd $(BUILD_DIR) && pg_buildext supported-versions); test -n "$$versions"; \
		version=$$(dpkg-parsechangelog -l$(BUILD_DIR)/debian/changelog -S Version); \
		suffix="$${version}_$$(dpkg --print-architecture)"; \
		for v in $$versions; do \
			cp postgresql-$$v-kyber_$$suffix.deb postgresql-$$v-kyber-dbgsym_$$suffix.*deb "$(PKG_OUTPUT_DIR)/"; \
		done

clean:
	rm -rf $(BUILD_DIR) *.buildinfo *.changes *.ddeb *.deb

.PHONY: all check-src setup build move clean
