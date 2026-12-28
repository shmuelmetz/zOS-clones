#!/usr/bin/env rexx
/* run-tests.rex -- the test harness for the zOS-clones projects.
   Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
   (Shmuel), 27 December 2026. License: MIT, with the repository.

   Usage, from any directory:
       rexx <repo>\tests\run-tests.rex [project ...] [-v]

   With no project named it runs every suite it finds. A suite is a
   directory tests\<project>\ holding files named t-*.rex; each is run as a
   separate program and reports through the routines in testlib.cls.

   Exit code: 0 when every test passed, 1 when any failed, 2 when the
   harness itself could not run (no suite found, interpreter missing).
   Nothing here is generated, and nothing it writes is committed. */

parse source . . myName
me = filespec('Location', myName)
sep = .File~separator
repo = me'..'sep
suites = .array~new

parse arg args
verbose = 0
wanted = .array~new
do while args \= ''
    parse var args word args
    select
        when word == '-v' | word == '--verbose' then verbose = 1
        otherwise wanted~append(word)
    end
end

call SysFileTree repo'tests'sep'*', 'dirs.', 'DO'
if dirs.0 = 0 then do
    say 'run-tests: no suite directory under' repo'tests'
    return 2
end
do i = 1 to dirs.0
    name = filespec('Name', strip(dirs.i, 'T', sep))
    if wanted~items > 0, \wanted~hasItem(name) then iterate
    suites~append(dirs.i)
end
if suites~items = 0 then do
    say 'run-tests: no suite matches' wanted~toString('l', ' ')
    return 2
end

total = 0; failed = 0; files = 0
do suite over suites
    call SysFileTree suite || sep || 't-*.rex', 'f.', 'FO'
    do i = 1 to f.0
        files = files + 1
        if verbose then say '--' f.i
        out = .array~new
        err = .array~new
        /* ::requires in a test is resolved against the current directory, so
           each test runs with its own suite directory current: a suite says
           ..\testlib.cls and means this repository's one. */
        here = directory()
        call directory suite
        address system 'rexx "'f.i'"' with output using (out) error using (err)
        rc_i = rc
        call directory here
        do line over err
            out~append(line)
        end
        do line over out
            parse var line tag rest
            select
                when tag == 'ok' then total = total + 1
                when tag == 'FAIL' then do
                    total = total + 1; failed = failed + 1
                    say 'FAIL' filespec('Name', f.i)':' rest
                end
                otherwise if verbose then say '   ' line
            end
        end
        if rc_i \= 0 then do
            failed = failed + 1
            say 'FAIL' filespec('Name', f.i)': the test program ended with rc' rc_i
        end
    end
end

if files = 0 then do
    say 'run-tests: the suites hold no t-*.rex program yet'
    return 2
end
say total 'assertions in' files 'programs,' failed 'failed'
if failed > 0 then return 1
return 0

::requires 'rexxutil' library
