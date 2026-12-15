export RUSTUP_TOOLCHAIN ?= 1.100.1
export CARGO_PROFILE_RELEASE_DEBUG := 2
export CARGO_PROFILE_RELEASE_STRIP := none
# Older debugedit cannot read DW_FORM_strx1 in pgrx's Clang macro object.
export BINDGEN_EXTRA_CLANG_ARGS += -gdwarf-4
export DPKG_EXPORT_BUILDFLAGS := 1
include /usr/share/dpkg/buildflags.mk

.NOTPARALLEL:
all: setup build move

# https://github.com/pinecone-io/pg_pinecone/archive/refs/tags/v0.15.0.tar.gz
TARBALL := pg_pinecone-0.15.0.tar.gz
SOURCE_TARBALL ?= ../SOURCES/$(TARBALL)
BUILD_DIR := build
PKG_OUTPUT_DIR ?= $(HOME)/ext/pkg
PG_VERSIONS ?= $(shell cat debian/pgversions)
PGRX_VERSION := 0.20.1
PATCHES := patches/pg-pinecone-0.15.0-pgrx-$(PGRX_VERSION).patch patches/pg-pinecone-0.15.0-compat.patch
export PGRX_HOME ?= $(abspath $(BUILD_DIR)/.pgrx)
export PATH := $(HOME)/.cargo/bin:$(PATH)

check-src:
	@test -f "$(SOURCE_TARBALL)" || { echo "missing $(SOURCE_TARBALL), run pig build get $(TARBALL) first"; exit 1; }
	@test -n "$(strip $(PG_VERSIONS))"
	@for v in $(PG_VERSIONS); do case "$$v" in 17|18|19) ;; *) echo "unsupported PostgreSQL $$v"; exit 1;; esac; done

setup: check-src $(PATCHES)
	rm -rf $(BUILD_DIR)
	mkdir -p $(BUILD_DIR)
	tar -C $(BUILD_DIR) --strip-components=1 -xf "$(SOURCE_TARBALL)"
	set -e; for p in $(PATCHES); do patch -d $(BUILD_DIR) --batch --forward --fuzz=0 -p1 < "$$p"; done
	cp -r debian $(BUILD_DIR)/
	printf '%s\n' $(PG_VERSIONS) > $(BUILD_DIR)/debian/pgversions
	set -eu; . /etc/os-release; test -n "$$VERSION_CODENAME"; \
		sed -i "1s/PGSTY)/PGSTY~$$VERSION_CODENAME)/" $(BUILD_DIR)/debian/changelog
	cd $(BUILD_DIR) && PG_SUPPORTED_VERSIONS="$(PG_VERSIONS)" pg_buildext updatecontrol

check-pgrx:
	@rustc --version
	@test "$$(cargo pgrx --version)" = "cargo-pgrx $(PGRX_VERSION)" || { echo "cargo-pgrx $(PGRX_VERSION) required"; exit 1; }

build: check-pgrx
	cd $(BUILD_DIR) && dpkg-checkbuilddeps
	cd $(BUILD_DIR) && cargo pgrx init $(foreach v,$(PG_VERSIONS),--pg$(v)=/usr/lib/postgresql/$(v)/bin/pg_config) --no-run
	cd $(BUILD_DIR) && sha256sum Cargo.lock > Cargo.lock.sha256 && cargo fetch --locked
	cd $(BUILD_DIR)/pg_pinecone && set -eu; \
		export RUSTFLAGS="$${RUSTFLAGS:-} -C link-arg=-Wl,--no-gc-sections"; \
		for v in $(PG_VERSIONS); do \
			bin=/usr/lib/postgresql/$$v/bin; \
			PATH="$$bin:$$PATH" CARGO_NET_OFFLINE=true cargo pgrx package --cargo=--locked \
				--no-default-features --features pg$$v --pg-config "$$bin/pg_config" \
				--out-dir "$$PWD/../package-$$v"; \
		done
	cd $(BUILD_DIR) && sha256sum -c Cargo.lock.sha256
	cd $(BUILD_DIR) && PG_SUPPORTED_VERSIONS="$(PG_VERSIONS)" dpkg-buildpackage -b -us -uc

move:
	mkdir -p "$(PKG_OUTPUT_DIR)"
	set -e; for v in $(PG_VERSIONS); do \
		cp postgresql-$$v-pg-pinecone_*.deb postgresql-$$v-pg-pinecone-dbgsym_*.*deb "$(PKG_OUTPUT_DIR)/"; \
	done

clean:
	rm -rf $(BUILD_DIR) *.buildinfo *.changes *.ddeb *.deb

.PHONY: all setup check-src check-pgrx build move clean
