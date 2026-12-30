# How this repository is built, and what it needs

Written by Claude (Opus 5) for Seymour J. Metz (H: Shmuel שמואל בן לייביש ולאה),
28 December 2026, at his request: "documentation of the build structure,
especially any requirement of specific tooling". License: MIT, with the
repository.

Platform order is Linux, macOS, Windows and BSD, in that order
([README.md](README.md), [framework.md](framework.md) section 9).

## What has to be installed

| Tool | Version used here | What needs it |
|---|---|---|
| GNAT (Ada 2022) | GCC 15.3 on Linux; Alire's `gnat_native` 16.1 on Windows | every Ada package |
| gprbuild | 26.0.1 | every `make` target that builds Ada |
| a C compiler | the GNAT build's gcc | `pds/src/posix/c_*.c` -- POSIX only |
| ooRexx | 5.2 on Windows, 5.x at /usr/local/bin/rexx on Linux | the whole test suite, and `make test` itself |
| XeLaTeX or LuaLaTeX, with `makeindex` and `biblatex` | any current TeX distribution (TeX Live, MiKTeX) | the manuals only (framework.md 8.2); nothing in `make all` or `make test` needs it |

Nothing else, and nothing but TeX for a manual. The suite needs no interpreter
beyond ooRexx and no utility beyond the compiler: where a test needs something the platform keeps (an
extended attribute), the repository builds the program that does it
(`pds/src/attrset.adb`).

**Linux, openSUSE Leap 16.1 (what was done on this machine):**
`gcc-ada` is in the distribution (`zypper install gcc-ada`, as root).
**gprbuild is not packaged**, so it comes from Alire: unpack the release
(`alr-2.1.1-bin-x86_64-linux.zip`) into `~/.local/bin`, then

    alr -n toolchain --select gnat_external          # finds /usr/bin/gnat
    alr -n --force toolchain --select gprbuild=26.0.1

`--force` is needed only because Alire warns about mixing an external GNAT
with a binary gprbuild; the mixture works. Alire 2.1 keeps toolchains in
`~/.local/share/alire/toolchains/`, and the Makefile looks there.

**The manuals** are built by their own targets, not by `make all`, so a
contributor who installs no TeX can still build and test every program here.
pdfLaTeX is not enough: the repository is UTF-8 and a byline carries Hebrew,
so a manual is built with XeLaTeX or LuaLaTeX.

**Windows:** the Alire cache under `%LOCALAPPDATA%\alire`, which the Makefile
also looks in. `gprbuild` finds the compiler through PATH, not through its own
path, so the Ada recipes put the toolchain on PATH for the length of the
command.

## The targets

`make codepage`, `make recordio`, `make pds` build the three shared services
in the order the specifications call for, and `make dcf` builds the device
description reader, the settings, the messages, the font metrics, and the
three commands a user runs -- `devcheck`, `pscript` and `fontcheck`
(`dcf/devices.gpr`, output in `build/dcf`); `make all` is the four.

Each of those targets also builds that project's test programs, which call
the packages they test (framework.md section 8, rule 13), from
`<project>/tests` into `build/<project>/tests` through `<project>/tests.gpr`.
They are separate projects on purpose: what is built for a user and what is
built to test it stay apart, so a test program is never installed and never
linked into a command. `make diagnostics` builds nothing else at all -- every
project compiles that service from `diagnostics/src`, so its own project is
its test program.
`dcf/devices.gpr` takes `TARGET_OS` as `pds.gpr` does, for the one thing in
DCF that follows the platform -- which device description is used when the
command names none -- and defaults it to `posix`; `build/dcf/devcheck
--default` prints what a build took. `make dcf` also builds that project's test programs, from `dcf/tests` into
`build/dcf/tests`: a test calls the package it tests, in the language of the
package, and only a test whose subject is a command's own interface runs a
command (framework.md section 8, rule 13). `make test`
runs every suite through `tests/run-tests.rex`; a suite whose program is not
built says so and is skipped, never silently passed.

## How a platform's code is chosen

There is no run-time choice and no conditional compilation above the layer.
`pds.gpr` declares `TARGET_OS` (`posix` or `windows`, defaulting to `posix`),
puts `src/<TARGET_OS>` on the source path, and names each platform body in its
`package Naming`:

    for Body ("Volume_Geometry") use "volume_geometry_" & TARGET_OS & ".adb";

So one `volume_geometry.ads` is compiled against exactly one body, every file
in the project has a name of its own, and the call from `Libraries.Pds` is an
ordinary static call. The Makefile passes `-XTARGET_OS` for the system it runs
on. One level down, `c_volume_posix.c` and `c_xattr_posix.c` use `#if
defined(__linux__) / __APPLE__ / __FreeBSD__ ...` for the systems that share
the POSIX body but spell a call differently, with an `#else` that leaves an
untaught system compiling.

A port therefore adds a directory, two bodies named for it, and two lines in
`package Naming` -- and changes nothing above them.

## Two things that bite

**Build out of the working tree on a second platform.** Building in a tree
shared with another system (`/mnt/c/...` from WSL) overwrites that system's
`build/`. Copy the tree first.

**A file system with no device reports no sector.** The sector reported is
the device's, so a tmpfs, a procfs or an overlay -- and a network share --
has none to give, and `--space` there says `device-sector none`. The space
itself is still modelled: a library is counted in clusters, which every file
system allocates in, so the suite's space tests run under `/tmp` as well as
on a disk. `TEMP` pointing at a disk-backed directory
(`TEMP=$HOME/zb-work make test`) is still worth having when you want the
device's own figures in the output.
