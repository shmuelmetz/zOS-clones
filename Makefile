# Makefile -- the one entry point for building and testing every project here.
# Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
# (Shmuel), 27 December 2026. License: MIT, with the repository.
#
# Nothing it produces is committed (framework.md section 8, rule 3): build
# output goes under build/, which .gitignore excludes.
#
# Targets:
#   make test        every test suite (needs ooRexx only)
#   make test-<p>    one suite: test-framework, test-dcf, test-ispf, test-wylbur
#   make tools       report which tools are present, and what each one is for
#   make clean       remove build/
#
# The Ada parts build only where GNAT is installed; `make tools` says whether
# it is. A missing GNAT stops the Ada targets, never the test suites.

REXX    ?= rexx
BUILD   ?= build

# GNAT may be on PATH, or installed by Alire, which keeps each toolchain in a
# cache directory of its own rather than on PATH. Look on PATH first, then ask
# Alire where its selected toolchain is, so a developer who installed GNAT
# either way needs no setting here. ALIRE_BIN can be set to override.
ALIRE_BIN ?= $(firstword $(wildcard $(LOCALAPPDATA)/alire/cache/toolchains/gnat_native_*/bin \
                                    $(HOME)/.local/share/alire/cache/toolchains/gnat_native_*/bin \
                                    $(HOME)/.alire/cache/toolchains/gnat_native_*/bin))
GNATMAKE ?= $(if $(shell command -v gnatmake 2>/dev/null),gnatmake,$(ALIRE_BIN)/gnatmake)
GPR_BIN  ?= $(firstword $(wildcard $(LOCALAPPDATA)/alire/cache/toolchains/gprbuild_*/bin \
                                   $(HOME)/.local/share/alire/cache/toolchains/gprbuild_*/bin \
                                   $(HOME)/.alire/cache/toolchains/gprbuild_*/bin))
GPRBUILD ?= $(if $(shell command -v gprbuild 2>/dev/null),gprbuild,$(GPR_BIN)/gprbuild)

PROJECTS = framework codepage dcf ispf wylbur

.PHONY: all test tools clean codepage $(addprefix test-,$(PROJECTS))

all: codepage

# The shared code page service and its first caller (framework.md section 2
# and 4.1). Needs GNAT; the test suite reports it as skipped without it.
codepage:
	$(GPRBUILD) -P codepage/cpconv.gpr

test: 
	$(REXX) tests/run-tests.rex

$(addprefix test-,$(PROJECTS)): test-%:
	$(REXX) tests/run-tests.rex $*

tools:
	@echo 'ooRexx   (test harness, utilities, dialogs, macros):' \
	  `$(REXX) -v 2>&1 | head -1 || echo MISSING`
	@echo 'gnatmake (Ada: editor buffer, formatter, code page conversion):' \
	  `$(GNATMAKE) --version 2>/dev/null | head -1 || echo 'MISSING -- install GNAT'`
	@echo 'gprbuild (Ada project builds):' \
	  `$(GPRBUILD) --version 2>/dev/null | head -1 || echo 'MISSING -- comes with GNAT'`
	@echo 'make     (this file):' `$(MAKE) --version | head -1`

clean:
	rm -rf $(BUILD)
