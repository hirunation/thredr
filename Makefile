# Thredr — super object & library foundry.
# This Makefile is the front door. Cat it: the entire install model is here.
#
#   make             run lint + tests (alias for 'make check')
#   make check       lint + tests
#   make lint        shellcheck every script in bin/ and libexec/
#   make test        run the bats test suite
#   make fmt         run shfmt -i 4 over every script (if shfmt is installed)
#   make doctor      run bin/thredr doctor to self-check the environment
#   make demo        run 'thredr demo' (scaffold + build + verify + release)
#   make pre-release run the full pre-tag gate (doctor + check + demo + tarball)
#   make install     install into $(PREFIX)/{bin,libexec/thredr,share/thredr}
#   make uninstall   remove the installed files
#   make tarball     produce dist/thredr-$(VERSION).tar.gz
#   make clean       remove build artifacts and dist/
#
# Tunables:
#   PREFIX     install prefix (default /usr/local)
#   DESTDIR    staging root prepended to all paths (for packaging)
#   VERSION    version string used by 'make tarball'

PREFIX  ?= /usr/local
DESTDIR ?=
SHELL    = /bin/sh

VERSION ?= $(shell awk -F\" '/^export THREDR_VERSION=/{print $$2; exit}' bin/thredr)

BIN_DIR     = $(DESTDIR)$(PREFIX)/bin
LIBEXEC_DIR = $(DESTDIR)$(PREFIX)/libexec/thredr
SHARE_DIR   = $(DESTDIR)$(PREFIX)/share/thredr

SCRIPTS_BIN     = bin/thredr
SCRIPTS_LIBEXEC = $(wildcard libexec/thredr-*) libexec/_common.sh libexec/thredr-env
SHARE_FILES     = $(wildcard share/profiles/*.env)

ALL_SH = $(SCRIPTS_BIN) $(SCRIPTS_LIBEXEC)

.PHONY: all check lint test fmt doctor demo pre-release install uninstall tarball clean help

all: check

check: lint test

# Recipe is one combined shell invocation so the early-exit when shellcheck
# is missing actually skips the run rather than just exiting one sub-shell.
lint:
	@set -e; \
	if ! command -v shellcheck >/dev/null 2>&1; then \
	    echo "shellcheck not installed - skipping (install: apt install shellcheck)"; \
	    exit 0; \
	fi; \
	echo "==> shellcheck"; \
	shellcheck -s sh -x $(ALL_SH); \
	echo "    ok ($(words $(ALL_SH)) files)"

test:
	@set -e; \
	if ! command -v bats >/dev/null 2>&1; then \
	    echo "bats not installed - skipping (install: apt install bats)"; \
	    exit 0; \
	fi; \
	echo "==> bats"; \
	cd test && THREDR_HOME=$(CURDIR) bats .

fmt:
	@set -e; \
	if ! command -v shfmt >/dev/null 2>&1; then \
	    echo "shfmt not installed - skipping"; \
	    exit 0; \
	fi; \
	echo "==> shfmt -w -i 4 -ln posix"; \
	shfmt -w -i 4 -ln posix $(ALL_SH)

doctor:
	@bin/thredr doctor

demo:
	@bin/thredr demo

# pre-release: the gate before tagging a version.
# Runs the full verification chain end-to-end and confirms the tarball builds.
# Exits non-zero on any failure. Run this before 'git tag'.
pre-release:
	@set -e; \
	echo "==> 1/4  doctor"; \
	bin/thredr doctor >/dev/null && echo "    ok"; \
	echo "==> 2/4  lint + test"; \
	$(MAKE) -s check; \
	echo "==> 3/4  demo (end-to-end smoke)"; \
	bin/thredr demo >/dev/null && echo "    ok"; \
	echo "==> 4/4  tarball"; \
	$(MAKE) -s tarball >/dev/null && \
	    echo "    dist/thredr-$(VERSION).tar.gz ready"; \
	echo ""; \
	echo "  thredr $(VERSION) — ready to tag"

install:
	@echo "==> install to $(BIN_DIR) / $(LIBEXEC_DIR) / $(SHARE_DIR)"
	@install -d $(BIN_DIR) $(LIBEXEC_DIR) $(SHARE_DIR)/profiles
	@install -m 0755 $(SCRIPTS_BIN)     $(BIN_DIR)/
	@install -m 0755 $(filter-out libexec/thredr-env libexec/_common.sh,$(SCRIPTS_LIBEXEC)) $(LIBEXEC_DIR)/
	@install -m 0644 libexec/_common.sh libexec/thredr-env         $(LIBEXEC_DIR)/
	@install -m 0644 $(SHARE_FILES)     $(SHARE_DIR)/profiles/
	@echo "    installed thredr $(VERSION)"
	@echo "    try: thredr doctor"

uninstall:
	@echo "==> uninstall from $(BIN_DIR) / $(LIBEXEC_DIR) / $(SHARE_DIR)"
	@rm -f  $(BIN_DIR)/thredr
	@rm -rf $(LIBEXEC_DIR) $(SHARE_DIR)
	@echo "    done"

tarball: clean
	@mkdir -p dist
	@echo "==> dist/thredr-$(VERSION).tar.gz"
	@tar -czf dist/thredr-$(VERSION).tar.gz Makefile bin libexec share test 2>/dev/null \
	    || tar -czf dist/thredr-$(VERSION).tar.gz Makefile bin libexec share
	@ls -lh dist/thredr-$(VERSION).tar.gz

clean:
	@rm -rf dist build .thredr

help:
	@awk 'NR>1 && /^#/{sub(/^# ?/,""); print; next} /^[a-zA-Z]/{exit}' $(MAKEFILE_LIST)
