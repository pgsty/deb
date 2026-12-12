PG_MAJOR ?= 18
FAMILY := orioledb
MODULES := engine
VERSION := 1.10.3
RELEASE := 3
ifeq ($(PG_MAJOR),16)
PG_VERSION := 16.15
PATCHSET := 50
else ifeq ($(PG_MAJOR),17)
PG_VERSION := 17.11
PATCHSET := 23
else ifeq ($(PG_MAJOR),18)
PG_VERSION := 18.6
PATCHSET := 4
else
$(error unsupported OrioleDB PostgreSQL major)
endif
include ../kernels/kernel.mk

orioledb: all
orioledb-16 orioledb-17 orioledb-18:
	$(MAKE) PG_MAJOR=$(@:orioledb-%=%) all
orioledb-all: orioledb-18 orioledb-17 orioledb-16
build16 build17 build18:
	$(MAKE) PG_MAJOR=$(@:build%=%) all
build-all: orioledb-all
