PG_MAJOR ?= 17
FAMILY := babelfish
MODULES := extensions
ifeq ($(PG_MAJOR),17)
PG_VERSION := 17.11
VERSION := 5.7.0
RELEASE := 3
else ifeq ($(PG_MAJOR),18)
PG_VERSION := 18.6
VERSION := 6.2.0
RELEASE := 4
else ifeq ($(PG_MAJOR),19)
PG_VERSION := 19.0
VERSION := 7.0.0~alpha1
RELEASE := 2
else
$(error unsupported Babelfish PostgreSQL major)
endif
include ../kernels/kernel.mk

build17 build18 build19:
	$(MAKE) PG_MAJOR=$(@:build%=%) all
