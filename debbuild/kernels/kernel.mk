# Called from a product recipe. Each part gets its own source tree and package job.
SOURCE_DIR ?= ../SOURCES
PKG_OUTPUT_DIR ?= $(HOME)/ext/pkg
PART ?= core
PRODUCT := $(FAMILY)-$(PG_MAJOR)
TREE := build-$(PG_MAJOR)-$(PART)
SUITE := $(shell . /etc/os-release && echo "$${VERSION_CODENAME:?missing suite}")
export PG_MAJOR PG_VERSION PRODUCT PART SUITE RELEASE VERSION PATCHSET
export SOURCE_DIR PKG_OUTPUT_DIR

.PHONY: all setup build move clean core extensions bundle install-sdk
.NOTPARALLEL:
all: move

setup:
	bash ../kernels/prepare.sh "$(TREE)"

build: setup
	cd $(TREE)/source && dpkg-buildpackage -b -us -uc

move: build
	mkdir -p "$(PKG_OUTPUT_DIR)"
	find "$(TREE)" -maxdepth 1 -type f \( -name '*.deb' -o -name '*.ddeb' -o -name '*.buildinfo' -o -name '*.changes' \) -exec cp -p {} "$(PKG_OUTPUT_DIR)/" \;

core:
	$(MAKE) PART=core all

extensions:
	$(foreach part,$(MODULES),$(MAKE) PART=$(part) all && ) :

# Use only in a disposable builder. Explicit local files, never a repository SDK.
install-sdk:
	flock -w 600 /run/lock/pgsty-kernel-sdk.lock dpkg --refuse-downgrade -i $(foreach part,core dev,"$(PKG_OUTPUT_DIR)/$(PRODUCT)-$(part)_$(VERSION)-$(RELEASE)PGSTY~$(SUITE)_$(shell dpkg --print-architecture).deb")

bundle: core install-sdk extensions

clean:
	rm -rf $(foreach part,core $(MODULES),build-$(PG_MAJOR)-$(part))
