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
