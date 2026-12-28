/* t-project-file.rex -- the build's own platform defaults.

   Shmuel, 28 December 2026: "whoosh! windoze is not the only platform".
   pds.gpr had defaulted TARGET_OS to "windows", so a bare gprbuild -- one run
   without the Makefile, which passes the system it is run on -- built the
   third platform of the four this project works in. The order is Linux,
   macOS, Windows and BSD (README.md; framework.md, "Ports", rule 1: "The
   order does not change for a port").

   A default is not something a reader notices, so it is checked here rather
   than remembered.

   Written with LLM assistance from Claude (Opus 5), 28 December 2026. */

gpr = .stream~new('../../pds/pds.gpr')~charin(1, 65536)
call stream '../../pds/pds.gpr', 'c', 'close'

call check 'the project file defaults to the first platform, not windows', ,
    gpr~pos('external ("TARGET_OS", "posix")') > 0, .true

call check 'and posix is the first of the kinds it lists', ,
    gpr~pos('type OS_Kind is ("posix", "windows")') > 0, .true

exit 0

::requires '../testlib.cls'
