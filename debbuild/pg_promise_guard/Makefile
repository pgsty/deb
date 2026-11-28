export PG_SUPPORTED_VERSIONS ?= $(shell cat debian/pgversions)
TARBALL := pg_promise_guard-0.2.11.tar.gz
SOURCE_TARBALL ?= ../SOURCES/$(TARBALL)
PKG_OUTPUT_DIR ?= $(HOME)/ext/pkg

all: move

setup:
	@test -s "$(SOURCE_TARBALL)" || (echo "missing $(TARBALL); run pig build get pg_promise_guard first" >&2; exit 1)
	rm -rf build
	mkdir build
	tar -C build --strip-components=1 -xf "$(SOURCE_TARBALL)"
	cp -r debian build/debian
	sed -i "1s/PGSTY)/PGSTY~$$(lsb_release -sc))/" build/debian/changelog

build: setup
	cd build && pg_buildext updatecontrol
	cd build && dpkg-buildpackage -b -us -uc

move: build
	mkdir -p "$(PKG_OUTPUT_DIR)"
	cp *.deb "$(PKG_OUTPUT_DIR)/"
	find . -maxdepth 1 -name '*.ddeb' -exec cp {} "$(PKG_OUTPUT_DIR)/" \;

clean:
	rm -rf build *.buildinfo *.changes *.ddeb *.deb

.PHONY: all setup build move clean
