/* testlib.cls -- what a test program uses to report.
   Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
   (Shmuel), 27 December 2026. License: MIT, with the repository.

   A test program says

       call check 'what it is', actual, expected

   and nothing else: run-tests.rex reads the 'ok' and 'FAIL' lines. Per
   framework.md section 8, rule 8, a failure names the particulars -- what
   was compared, what came back and what was expected -- and never reports
   the requirement in place of the error. */

::routine check public
    use strict arg what, actual, expected
    if actual == expected then do
        say 'ok' what
        return 1
    end
    say 'FAIL' what'-- got "'actual'", expected "'expected'"'
    return 0

::routine checkRaises public
    use strict arg what, code, block
    /* block: a .Routine or a string of Rexx to run; passes when it raises
       the named condition. */
    if block~isA(.string) then block = .Routine~new('block', block)
    signal on syntax name caught
    block~call
    say 'FAIL' what'-- expected the condition' code', nothing was raised'
    return 0
caught:
    got = condition('O')~code
    if abbrev(got, code) | abbrev(code, got) then do
        say 'ok' what
        return 1
    end
    say 'FAIL' what'-- expected the condition' code', got' got
    return 0

/* A path built from its parts with this system's separator.

   A test runs the programs it tests through ADDRESS SYSTEM, and on Windows
   that goes to cmd.exe, which reads a command beginning "../.." as the
   command ".." with switches: "'..' is not recognized as an internal or
   external command". Written with backslashes instead, the same literal
   fails on every POSIX system. So no test spells a separator; it says

       exe = path('..', '..', 'build', 'pds', 'pdsutil.exe')

   and this routine supplies the separator (Shmuel, 28 December 2026:
   "windoze is not the only platform"). */
::routine path public
    joined = ''
    do i = 1 to arg()
        if joined \== '' then joined = joined || .File~separator
        joined = joined || arg(i)
    end
    return joined
