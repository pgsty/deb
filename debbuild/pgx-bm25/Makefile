all: move

# https://github.com/pgexperts/pgx-bm25/archive/refs/tags/v1.0.1.tar.gz
# SHA256: 5def26398e065d08da14c37c79c0cfc91c158a389bd3027e13dea46e125293c7
TARBALL := pgx-bm25-1.0.1.tar.gz
SOURCE_TARBALL ?= ../SOURCES/$(TARBALL)
PG_VERSIONS := 17 18 19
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
		cp postgresql-$$v-pgx-bm25_1.0.1-*.deb "$(PKG_OUTPUT_DIR)/"; \
		cp postgresql-$$v-pgx-bm25-dbgsym_1.0.1-*.*deb "$(PKG_OUTPUT_DIR)/"; \
	done

clean:
	rm -rf build *.buildinfo *.changes *.ddeb *.deb

.PHONY: all check-src setup build move clean
