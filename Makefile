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
GNATMAKE?= gnatmake
GPRBUILD?= gprbuild
BUILD   ?= build

PROJECTS = framework dcf ispf wylbur

.PHONY: test tools clean $(addprefix test-,$(PROJECTS))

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
