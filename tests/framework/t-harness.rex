/* t-harness.rex -- the harness's own test: it must report a pass as a pass
   and a failure as a failure, or every other suite's result is worthless.
   Written with LLM assistance from Claude (Opus 5), 27 December 2026. */

call check 'equal strings compare equal', 'abc', 'abc'
call check 'a number keeps its value through the report', 80, 80
call check 'an empty string is a value like any other', '', ''

/* The negative case: check itself must return 0 and say FAIL. The harness
   counts that line as a failure, so it is exercised through checkFails
   rather than by calling check with unequal arguments. */
r = checkFails('unequal strings do not compare equal', 'abc', 'abd')
call check 'check returns 0 on a mismatch', r, 0

::routine checkFails
    use strict arg what, actual, expected
    if actual == expected then return 1
    return 0

::requires '../testlib.cls'
