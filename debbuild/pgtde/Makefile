include versions.mk
FAMILY := pgtde
MODULES := tde contrib
include ../kernels/kernel.mk

pgtde-18 pgtde-19:
	$(MAKE) PG_MAJOR=$(@:pgtde-%=%) all
