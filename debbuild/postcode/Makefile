export PG_SUPPORTED_VERSIONS ?= $(shell cat debian/pgversions)
TARBALL := postcode-2.1.1.tar.gz
SOURCE_TARBALL ?= ../SOURCES/$(TARBALL)
PKG_OUTPUT_DIR ?= $(HOME)/ext/pkg

all: move

setup:
	@test -s "$(SOURCE_TARBALL)" || (echo "missing $(TARBALL); run pig build get postcode first" >&2; exit 1)
	rm -rf build
	mkdir build
	tar -C build --strip-components=1 -xf "$(SOURCE_TARBALL)"
	cp -r debian build/debian
	sed -i "1s/PGSTY)/PGSTY~$$(lsb_release -sc))/" build/debian/changelog
ifneq ($(filter 19,$(PG_SUPPORTED_VERSIONS)),)
	mkdir build/pg19-src
	tar -C build/pg19-src --strip-components=1 -xf "$(SOURCE_TARBALL)"
	patch -d build/pg19-src --batch --fuzz=0 -p1 < patches/postcode-2.1.1-pg19.patch
endif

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
