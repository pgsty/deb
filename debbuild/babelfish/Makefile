all: setup build move

PG_MAJOR ?= 17
ifeq ($(PG_MAJOR),17)
PG_VERSION ?= 17.11
BBF_VERSION ?= 5.7.0
DEB_VERSION ?= $(BBF_VERSION)-2PGSTY
else ifeq ($(PG_MAJOR),18)
PG_VERSION ?= 18.6
BBF_VERSION ?= 6.2.0
DEB_VERSION ?= $(BBF_VERSION)-3PGSTY
TDS_TLS_PATCH := babelfish-6.2.0-pg18-tds-tls.patch
else ifeq ($(PG_MAJOR),19)
PG_VERSION ?= 19.0
BBF_VERSION ?= 7.0.0~alpha1
DEB_VERSION ?= $(BBF_VERSION)-1PGSTY
else
$(error babelfish supports PG_MAJOR 17, 18 or 19)
endif
TARBALL := babelfish-$(PG_MAJOR)-$(PG_VERSION)-$(BBF_VERSION).tar.gz
SOURCE_TARBALL ?= ../SOURCES/$(TARBALL)
BUILD_DIR := build

build17 build18 build19:
	$(MAKE) PG_MAJOR=$(@:build%=%) all

check-src:
	@test -f "$(SOURCE_TARBALL)" || (echo "missing $(SOURCE_TARBALL), run pig build get babelfish-$(PG_MAJOR) first"; exit 1)

# prepare directory
setup: check-src
	rm -rf $(BUILD_DIR); mkdir -p $(BUILD_DIR)
	tar -C $(BUILD_DIR) --strip-components=1 -xf $(SOURCE_TARBALL)
	mkdir -p $(BUILD_DIR)/buildsrc/contrib
	cp -a $(BUILD_DIR)/postgresql_modified_for_babelfish/. $(BUILD_DIR)/buildsrc/
	sed -E -i 's/(Babelfish|PostgreSQL) \$$PG_VERSION on /PostgreSQL $$PG_VERSION (Babelfish $(subst ~,-,$(BBF_VERSION))) on /' $(BUILD_DIR)/buildsrc/configure $(BUILD_DIR)/buildsrc/configure.ac
	for ext in babelfishpg_money babelfishpg_common babelfishpg_tsql babelfishpg_tds; do \
		cp -a $(BUILD_DIR)/babelfish_extensions/contrib/$$ext $(BUILD_DIR)/buildsrc/contrib/; \
	done
	rm -rf $(BUILD_DIR)/buildsrc/debian; cp -r debian $(BUILD_DIR)/buildsrc/debian
ifeq ($(PG_MAJOR),18)
	cp pg18/$(TDS_TLS_PATCH) $(BUILD_DIR)/buildsrc/debian/patches/
	echo $(TDS_TLS_PATCH) >> $(BUILD_DIR)/buildsrc/debian/patches/series
endif
ifeq ($(PG_MAJOR),19)
	cp changelog $(BUILD_DIR)/buildsrc/debian/changelog
else
	{ cat changelog; echo; $(if $(filter 18,$(PG_MAJOR)),sed 's/@DEB_VERSION@/6.2.0-2PGSTY/' pg18/changelog; echo;) sed 's/@DEB_VERSION@/$(BBF_VERSION)-1PGSTY/' debian/changelog; } > $(BUILD_DIR)/buildsrc/debian/changelog
endif
	OS_CODENAME=$$(lsb_release -sc 2>/dev/null || true); \
	if [ -z "$$OS_CODENAME" ] && [ -r /etc/os-release ]; then \
		. /etc/os-release; \
		OS_CODENAME=$${VERSION_CODENAME:-$${UBUNTU_CODENAME:-}}; \
	fi; \
	OS_CODENAME=$${OS_CODENAME:-unknown}; \
	perl -pi -e "s/\\@PG_MAJOR\\@/$(PG_MAJOR)/g; s/\\@PG_VERSION\\@/$(PG_VERSION)/g; s/\\@BBF_VERSION\\@/$(BBF_VERSION)/g; s/\\@DEB_VERSION\\@/$(DEB_VERSION)/g; s/\\@CODENAME\\@/$${OS_CODENAME}/g" \
		$(BUILD_DIR)/buildsrc/debian/control \
		$(BUILD_DIR)/buildsrc/debian/changelog \
		$(BUILD_DIR)/buildsrc/debian/install \
		$(BUILD_DIR)/buildsrc/debian/rules; \
	for f in \
		$(BUILD_DIR)/buildsrc/contrib/babelfishpg_common/Makefile \
		$(BUILD_DIR)/buildsrc/contrib/babelfishpg_money/Makefile \
		$(BUILD_DIR)/buildsrc/contrib/babelfishpg_tds/Makefile \
		$(BUILD_DIR)/buildsrc/contrib/babelfishpg_tsql/Makefile; do \
		sed -i '/^PG_CFLAGS += .*BBF_AFTER_WERROR_CFLAGS/! s|^\(PG_CFLAGS += .*-Werror\)|\1 $$(BBF_AFTER_WERROR_CFLAGS)|' $$f; \
	done; \
	if [ "$$OS_CODENAME" = "resolute" ]; then \
		perl -pi -e 's/typedef bool \(\*pltsql_is_partitioned_table_reloptions_allowed_hook_type\)\(\);/typedef bool (*pltsql_is_partitioned_table_reloptions_allowed_hook_type)(Datum reloptions);/g' \
			$(BUILD_DIR)/buildsrc/src/include/access/reloptions.h; \
		perl -pi -e 's/^([[:blank:]]*)char[[:blank:]]*\*pos;/$$1const char *pos;/' $(BUILD_DIR)/buildsrc/contrib/babelfishpg_tds/src/backend/tds/tdsrpc.c; \
	fi

# building deb
build:
	cd $(BUILD_DIR)/buildsrc && dpkg-buildpackage -b -us -uc

# collect deb
move:
	mkdir -p ~/ext/pkg && cp $(BUILD_DIR)/*.deb ~/ext/pkg/ && find $(BUILD_DIR) -maxdepth 1 -type f -name '*.ddeb' -exec cp {} ~/ext/pkg/ \;

# remove building artifacts
clean:
	rm -rf $(BUILD_DIR) *.buildinfo *.changes *.ddeb *.deb

.PHONY: all build17 build18 build19 check-src setup update build move clean ls
