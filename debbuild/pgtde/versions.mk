PG_MAJOR ?= 18

# Sub-makes may inherit another major from the parent. Select the actual pair here.
# Other extension versions are locked in pgtde-$(PG_VERSION)-contrib.sha256.
ifeq ($(PG_MAJOR),18)
PG_VERSION := 18.7
PGTDE_VERSION := 2.2.2
else ifeq ($(PG_MAJOR),19)
PG_VERSION := 19.0
PGTDE_VERSION := 2.3.0
else
$(error pgtde supports PG_MAJOR=18 or 19)
endif

PERCONA_RELEASE ?= 1
PKG_REV ?= 5PGSTY
VERSION := $(PG_VERSION)
RELEASE := $(patsubst %PGSTY,%,$(PKG_REV))
export PERCONA_RELEASE PGTDE_VERSION
