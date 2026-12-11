include versions.mk

all: setup build move

BUILD_DIR := build-$(PG_MAJOR)
ifeq ($(PG_MAJOR),18)
BUILD_DIR := build
endif
SOURCE_MANIFEST := pgtde-$(PG_VERSION).sources.sha256

check-src:
	@test -f "$(CORE_SOURCE)" || (echo "missing $(CORE_SOURCE), run: pig build get $(CORE_TARBALL); if needed, copy only $(CORE_TARBALL) into $(SOURCE_DIR)"; exit 1)
	@test -f "$(TDE_SOURCE)" || (echo "missing $(TDE_SOURCE), run: pig build get $(TDE_TARBALL); if needed, copy only $(TDE_TARBALL) into $(SOURCE_DIR)"; exit 1)
	@test -f "$(PG_CONFIG_SOURCE)" || (echo "missing $(PG_CONFIG_SOURCE), copy only $(PG_CONFIG_WRAPPER) into $(SOURCE_DIR)"; exit 1)
	@test -f "$(SFCGAL_CONFIG_SOURCE)" || (echo "missing $(SFCGAL_CONFIG_SOURCE), copy only $(SFCGAL_CONFIG_WRAPPER) into $(SOURCE_DIR)"; exit 1)
	@test -f "$(POSTGIS_SOURCE)" || (echo "missing $(POSTGIS_SOURCE), copy only $(POSTGIS_TARBALL) into $(SOURCE_DIR)"; exit 1)
	@test -f "$(PGVECTOR_SOURCE)" || (echo "missing $(PGVECTOR_SOURCE), copy only $(PGVECTOR_TARBALL) into $(SOURCE_DIR)"; exit 1)
	@test -f "$(WAL2JSON_SOURCE)" || (echo "missing $(WAL2JSON_SOURCE), copy only $(WAL2JSON_TARBALL) into $(SOURCE_DIR)"; exit 1)
	@test -f "$(PGREPACK_SOURCE)" || (echo "missing $(PGREPACK_SOURCE), copy only $(PGREPACK_TARBALL) into $(SOURCE_DIR)"; exit 1)
	@test -f "$(PGAUDIT_SOURCE)" || (echo "missing $(PGAUDIT_SOURCE), copy only $(PGAUDIT_TARBALL) into $(SOURCE_DIR)"; exit 1)
	@test -f "$(SET_USER_SOURCE)" || (echo "missing $(SET_USER_SOURCE), copy only $(SET_USER_TARBALL) into $(SOURCE_DIR)"; exit 1)
	@test -f "$(PG_STAT_MONITOR_SOURCE)" || (echo "missing $(PG_STAT_MONITOR_SOURCE), copy only $(PG_STAT_MONITOR_TARBALL) into $(SOURCE_DIR)"; exit 1)
	@test -f "$(PG_GATHER_SOURCE)" || (echo "missing $(PG_GATHER_SOURCE), copy only $(PG_GATHER_TARBALL) into $(SOURCE_DIR)"; exit 1)
	@cd "$(SOURCE_DIR)" && sha256sum --check "$(abspath $(SOURCE_MANIFEST))"

setup: check-src
	rm -rf $(BUILD_DIR); mkdir -p $(BUILD_DIR)
	tar -C $(BUILD_DIR) --strip-components=1 -xf "$(CORE_SOURCE)"
	cd $(BUILD_DIR) && sed -i 's/"PostgreSQL \$$PG_VERSION on /"PostgreSQL $(PG_VERSION) (Percona Server for PostgreSQL $(PG_VERSION).$(PERCONA_RELEASE)) on /' configure configure.ac
	tar -C $(BUILD_DIR) -xf "$(TDE_SOURCE)"
	mv $(BUILD_DIR)/percona-pg_tde$(PG_MAJOR)-$(PGTDE_VERSION) $(BUILD_DIR)/.pg_tde-src
	tar -C $(BUILD_DIR) -xf "$(POSTGIS_SOURCE)"
	mv $(BUILD_DIR)/percona-postgis-$(POSTGIS_VERSION) $(BUILD_DIR)/.postgis-src
	patch -d $(BUILD_DIR)/.postgis-src -p1 --fuzz=0 < patches/postgis-CVE-2026-144604.patch
	patch -d $(BUILD_DIR)/.postgis-src -p1 --fuzz=0 < patches/postgis-CVE-2026-144605.patch
	tar -C $(BUILD_DIR) -xf "$(PGVECTOR_SOURCE)"
	mv $(BUILD_DIR)/pgvector-$(PGVECTOR_VERSION) $(BUILD_DIR)/.pgvector-src
	tar -C $(BUILD_DIR) -xf "$(WAL2JSON_SOURCE)"
	mv $(BUILD_DIR)/percona-wal2json-$(WAL2JSON_VERSION) $(BUILD_DIR)/.wal2json-src
	tar -C $(BUILD_DIR) -xf "$(PGREPACK_SOURCE)"
	mv $(BUILD_DIR)/percona-pg_repack-$(PGREPACK_VERSION) $(BUILD_DIR)/.pg_repack-src
	tar -C $(BUILD_DIR) -xf "$(PGAUDIT_SOURCE)"
	mv $(BUILD_DIR)/percona-pgaudit-$(PGAUDIT_VERSION) $(BUILD_DIR)/.pgaudit-src
	tar -C $(BUILD_DIR) -xf "$(SET_USER_SOURCE)"
	mv $(BUILD_DIR)/percona-pgaudit$(PG_MAJOR)_set_user-$(SET_USER_VERSION) $(BUILD_DIR)/.set_user-src
	tar -C $(BUILD_DIR) -xf "$(PG_STAT_MONITOR_SOURCE)"
	mv $(BUILD_DIR)/percona-pg_stat_monitor-$(PG_STAT_MONITOR_VERSION) $(BUILD_DIR)/.pg_stat_monitor-src
	tar -C $(BUILD_DIR) -xf "$(PG_GATHER_SOURCE)"
	mv $(BUILD_DIR)/percona-pg_gather-$(PG_GATHER_VERSION) $(BUILD_DIR)/.pg_gather-src
ifeq ($(PG_MAJOR),19)
	tar -C $(BUILD_DIR) -xf "$(SOURCE_DIR)/percona-address-standardizer19-$(POSTGIS_VERSION).tar.gz"
	mv $(BUILD_DIR)/percona-address-standardizer19-$(POSTGIS_VERSION) $(BUILD_DIR)/.address-standardizer-src
	tar -C $(BUILD_DIR) -xf "$(SOURCE_DIR)/percona-postgis-tiger-geocoder19-$(TIGER_VERSION).tar.gz"
	mv $(BUILD_DIR)/percona-postgis-tiger-geocoder19-$(TIGER_VERSION) $(BUILD_DIR)/.tiger-geocoder-src
endif
	sed 's|^prefix=/usr/pgtde-18$$|prefix=/usr/pgtde-$(PG_MAJOR)|' "$(PG_CONFIG_SOURCE)" > $(BUILD_DIR)/.pgtde-pg-config
	chmod 0755 $(BUILD_DIR)/.pgtde-pg-config
	cp "$(SFCGAL_CONFIG_SOURCE)" $(BUILD_DIR)/.pgtde-sfcgal-config
	chmod 0755 $(BUILD_DIR)/.pgtde-sfcgal-config
	rm -rf $(BUILD_DIR)/debian; cp -r debian $(BUILD_DIR)/debian
	for suffix in .lintian-overrides -contrib.lintian-overrides; do \
		mv "$(BUILD_DIR)/debian/pgtde-@PG_MAJOR@$$suffix" "$(BUILD_DIR)/debian/$(PACKAGE)$$suffix"; \
	done
	find $(BUILD_DIR)/debian -type f -exec perl -pi -e \
		's/\@PG_MAJOR\@/$(PG_MAJOR)/g; s/\@PG_VERSION\@/$(PG_VERSION)/g; s/\@PERCONA_RELEASE\@/$(PERCONA_RELEASE)/g; s/\@PGTDE_VERSION\@/$(PGTDE_VERSION)/g; s/\@PKG_REV\@/$(PKG_REV)/g' {} +
	OS_CODENAME=$$(lsb_release -sc 2>/dev/null || true); \
	if [ -z "$$OS_CODENAME" ] && [ -r /etc/os-release ]; then \
		. /etc/os-release; \
		OS_CODENAME=$${VERSION_CODENAME:-$${UBUNTU_CODENAME:-}}; \
	fi; \
	OS_CODENAME=$${OS_CODENAME:-unknown}; \
	perl -pi -e 'if ($$. == 1) { s/PGSTY\)/PGSTY~'"$${OS_CODENAME}"'\)/; s/\) unstable;/\) '"$${OS_CODENAME}"';/ }' $(BUILD_DIR)/debian/changelog

build:
	cd $(BUILD_DIR) && dpkg-buildpackage -b -us -uc

move:
	mkdir -p $(PKG_OUTPUT_DIR)
	cp $(PACKAGE)_*.deb $(PACKAGE)-contrib_*.deb $(PKG_OUTPUT_DIR)/
	find . -maxdepth 1 -type f \( -name '$(PACKAGE)*-dbgsym_*.deb' -o -name '$(PACKAGE)*-dbgsym_*.ddeb' \) -exec cp {} $(PKG_OUTPUT_DIR)/ \;

clean:
	rm -rf $(BUILD_DIR) $(PACKAGE)_*.buildinfo $(PACKAGE)_*.changes $(PACKAGE)_*.deb \
		$(PACKAGE)-contrib_*.deb $(PACKAGE)-dbgsym_*.*deb $(PACKAGE)-contrib-dbgsym_*.*deb

pgtde-18 pgtde-19:
	$(MAKE) PG_MAJOR=$(@:pgtde-%=%) all

.PHONY: all check-src setup build move clean pgtde-18 pgtde-19
.NOTPARALLEL:
