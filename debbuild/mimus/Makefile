COMPONENT ?= kernel
MIMUS_INPUT ?=
PKG_OUTPUT_DIR ?= $(HOME)/ext/pkg
export MIMUS_INPUT PKG_OUTPUT_DIR

.PHONY: all
all:
	bash build-deb.sh "$(COMPONENT)"

.PHONY: install-sdk
install-sdk:
	set -e; version=$$(dpkg-parsechangelog -ldebian/changelog -S Version)~$$(. /etc/os-release && echo "$$VERSION_CODENAME"); \
	flock -w 600 /run/lock/pgsty-kernel-sdk.lock dpkg --refuse-downgrade -i $(foreach name,mimus-19 mimus-19-dev mimus-19-contrib,"$(PKG_OUTPUT_DIR)/$(name)_$${version}_$(shell dpkg --print-architecture).deb")
