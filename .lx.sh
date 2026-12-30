#!/bin/bash
#  Build every project and run every suite in a clean copy of the repository
#  under WSL. A script, not a command string: the outer shell expands a
#  $variable inside one before WSL's shell ever sees it (framework.md section
#  8, rule 13, the shell-semantics example).
set -u
tree=/tmp/zoslin
rm -rf "$tree"
mkdir -p "$tree"
cd /mnt/c/Users/Owner/repos/zOS-clones || exit 1
cp -r dcf diagnostics pds codepage recordio tests Makefile "$tree"/
export PATH="/home/shmuel/.local/share/alire/toolchains/gprbuild_26.0.1_e3f27f25/bin:$PATH"
cd "$tree" || exit 1
for project in diagnostics/tests.gpr codepage/cpconv.gpr codepage/tests.gpr \
               recordio/recio.gpr recordio/tests.gpr pds/pds.gpr \
               pds/tests.gpr dcf/devices.gpr dcf/tests.gpr; do
    out=$(gprbuild -q -P "$project" -XTARGET_OS=posix 2>&1 \
          | grep -iE "error" | head -3)
    if [ -n "$out" ]; then
        echo "-- $project"
        echo "$out"
    fi
done
TEMP=/tmp rexx tests/run-tests.rex --verbose 2>&1 | grep -E "assertions in|FAIL"
