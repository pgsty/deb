COMPONENT ?= kernel
MIMUS_INPUT ?=
PKG_OUTPUT_DIR ?= $(HOME)/ext/pkg
export MIMUS_INPUT PKG_OUTPUT_DIR

.PHONY: all
all:
	bash build-deb.sh "$(COMPONENT)"
