all: move

# https://github.com/apjapj/pg_lock_tree/archive/refs/tags/v1.5.2.tar.gz
# SHA256: 1dddac6401634c1e273a0e7e6cf0f54eaa6bda4103d66a7ddf9f58db823faf86
TARBALL := pg_lock_tree-1.5.2.tar.gz
SOURCE_TARBALL ?= ../SOURCES/$(TARBALL)
PG_VERSIONS := 15 16 17 18 19
export PG_SUPPORTED_VERSIONS ?= $(PG_VERSIONS)
PKG_OUTPUT_DIR ?= $(HOME)/ext/pkg

check-src:
	@test -f "$(SOURCE_TARBALL)" || (echo "missing $(SOURCE_TARBALL), run pig build get $(TARBALL) first"; exit 1)

setup: check-src
	rm -rf build
	mkdir build
	tar -C build --strip-components=1 -xf "$(SOURCE_TARBALL)"
	rm -rf build/debian
	cp -r debian build/
	printf '%s\n' $(PG_VERSIONS) > build/debian/pgversions
	. /etc/os-release && test -n "$$VERSION_CODENAME" && \
		sed -i "1s/PGSTY)/PGSTY~$$VERSION_CODENAME)/" build/debian/changelog

build: setup
	cd build && pg_buildext updatecontrol
	cd build && dpkg-buildpackage -b -us -uc

move: build
	mkdir -p "$(PKG_OUTPUT_DIR)"
	set -e; for v in $(PG_VERSIONS); do \
		cp postgresql-$$v-pg-lock-tree_1.5.2-*.deb "$(PKG_OUTPUT_DIR)/"; \
	done

clean:
	rm -rf build *.buildinfo *.changes *.ddeb *.deb

.PHONY: all check-src setup build move clean
