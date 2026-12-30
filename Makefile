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
                                   $(HOME)/.local/share/alire/toolchains/gprbuild_*/bin \
                                   $(HOME)/.local/share/alire/cache/toolchains/gprbuild_*/bin \
                                   $(HOME)/.alire/cache/toolchains/gprbuild_*/bin))
# $(LOCALAPPDATA) carries backslashes and a drive letter; neither survives a
# shell command line here, so both cached directories are converted to POSIX
# form where cygpath exists and passed through where it does not.
posix = $(if $(1),$(shell cygpath -u "$(1)" 2>/dev/null || echo "$(1)"))
ALIRE_BIN := $(call posix,$(ALIRE_BIN))
GPR_BIN   := $(call posix,$(GPR_BIN))

GPRBUILD ?= $(if $(shell command -v gprbuild 2>/dev/null),gprbuild,$(GPR_BIN)/gprbuild)

# gprbuild locates the Ada compiler through PATH, not through the path it was
# itself invoked by, so an Alire toolchain that is not on PATH leaves it saying
# "no compiler for language Ada". The Ada recipes below therefore put the
# toolchain on PATH for the length of the command. On Windows the cached path
# starts with a drive letter, which cannot go into a colon-separated PATH, so it
# is converted where cygpath exists and passed through where it does not.
ALIRE_PATH := $(ALIRE_BIN)
# Extended attributes are reached differently on Windows (alternate data
# streams) and on POSIX systems (user.* attributes through a small C layer),
# so pds.gpr has one body per operating system and this picks it.
TARGET_OS ?= $(if $(filter Windows_NT,$(OS)),windows,posix)
WITH_GNAT   = PATH="$(ALIRE_PATH):$$PATH"

PROJECTS = framework codepage recordio diagnostics pds dcf ispf wylbur

.PHONY: all test tools clean codepage recordio diagnostics lines pds dcf $(addprefix test-,$(PROJECTS))

all: codepage recordio diagnostics lines pds dcf

# The shared code page service and its first caller (framework.md section 2
# and 4.1). Needs GNAT; the test suite reports it as skipped without it.
codepage:
	$(WITH_GNAT) $(GPRBUILD) -P codepage/cpconv.gpr
	$(WITH_GNAT) $(GPRBUILD) -P codepage/tests.gpr

# The shared record I/O service: a member's octets read as records and records
# written back, through the code page service (framework.md section 4.1).
recordio:
	$(WITH_GNAT) $(GPRBUILD) -P recordio/recio.gpr
	$(WITH_GNAT) $(GPRBUILD) -P recordio/tests.gpr

# The diagnostics service's test program. Every project compiles the service
# from diagnostics/src, so there is nothing of its own to build for a user:
# this target builds the Ada program that calls it (framework.md section 8,
# rule 13), which is how the service is tested on its own.
diagnostics:
	$(WITH_GNAT) $(GPRBUILD) -P diagnostics/tests.gpr

# The shared line sequence (lines/REQUIREMENTS.md): insert, delete, replace
# and append over ordered lines, which the editors' workspace is built on and
# DCF uses for a working file's sequences (framework.md section 4.2). Like the
# diagnostics service it has no command of its own, so this target builds the
# Ada program that calls it (framework.md section 8, rule 13).
lines:
	$(WITH_GNAT) $(GPRBUILD) -P lines/tests.gpr

# The device description reader and the devcheck command the DCF tests drive
# (dcf/device-description.md). The formatter reads a description through this
# package, which is why it is Ada and not the ooRexx the first version was.
dcf:
	$(WITH_GNAT) $(GPRBUILD) -P dcf/devices.gpr -XTARGET_OS=$(TARGET_OS)
	$(WITH_GNAT) $(GPRBUILD) -P dcf/tests.gpr -XTARGET_OS=$(TARGET_OS)

# The simulated partitioned data set: the library, the directory entry and
# the pdsutil command the tests drive (framework.md section 4.1).
pds:
	$(WITH_GNAT) $(GPRBUILD) -P pds/pds.gpr -XTARGET_OS=$(TARGET_OS)
	$(WITH_GNAT) $(GPRBUILD) -P pds/tests.gpr -XTARGET_OS=$(TARGET_OS)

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
