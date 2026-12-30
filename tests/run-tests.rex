#!/usr/bin/env rexx
/* run-tests.rex -- the test harness for the zOS-clones projects.
   Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
   (Shmuel), 27 December 2026. License: MIT, with the repository.

   Usage, from any directory:
       rexx <repo>\tests\run-tests.rex [project ...] [-v]

   With no project named it runs every suite it finds. A suite is a
   directory tests\<project>\ holding files named t-*.rex, and, for a project
   whose code is Ada, the test programs built from <project>\tests into
   build\<project>\tests and named t_*. Each is run as a separate program
   and reports in one protocol -- a line "ok <what>", a line
   "FAIL <what> -- got <x>, wanted <y>" -- which the ooRexx routines in
   testlib.cls and the Ada package tests\ada\checks.ads both write.

   A test program is in the language of the thing it tests, and calls it:
   Shmuel, 30 December 2026, "corollary to Rube Goldberg: test harnesses
   should use methods and routines, not host commands". The one host command
   left is this runner starting each test program, and a suite that tests a
   command's own interface -- its arguments, its exit status -- where the
   process is the subject rather than the scaffolding.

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

/* A project's suite is its directory under tests, and it is also whatever
   test programs its build holds under build\<project>\tests. A project
   whose tests are all Ada has no directory under tests at all -- diagnostics
   is the first -- so the two places are read and the names merged, or the
   Ada programs of such a project would be silently left out of the run. A
   suite that is found twice is run once. */
names = .array~new
call SysFileTree repo'tests'sep'*', 'dirs.', 'DO'
do i = 1 to dirs.0
    names~append(filespec('Name', strip(dirs.i, 'T', sep)))
end
call SysFileTree repo'build'sep'*', 'built.', 'DO'
do i = 1 to built.0
    /* build\<project>, which is a project's suite when it holds tests. */
    this = filespec('Name', strip(built.i, 'T', sep))
    if \.File~new(strip(built.i, 'T', sep) || sep'tests')~exists then iterate
    if \names~hasItem(this) then names~append(this)
end
if names~items = 0 then do
    say 'run-tests: no suite directory under' repo'tests'
    return 2
end
do name over names
    if wanted~items > 0, \wanted~hasItem(name) then iterate
    suites~append(repo'tests'sep || name || sep)
end
if suites~items = 0 then do
    say 'run-tests: no suite matches' wanted~toString('l', ' ')
    return 2
end

total = 0; failed = 0; files = 0
do suite over suites
    name = filespec('Name', strip(suite, 'T', sep))

    /* The Ada test programs of this project, which call the packages they
       test. They are run from the repository root, since a test naming a
       shipped library names it as the repository holds it. */
    built = repo'build'sep || name || sep'tests'sep't_*'
    if sep == '\' then built = built'.exe'
    call SysFileTree built, 'ada.', 'FO'
    do i = 1 to ada.0
        files = files + 1
        if verbose then say '--' ada.i
        out = .array~new
        err = .array~new
        here = directory()
        call directory strip(repo, 'T', sep)
        address command '"'ada.i'"' with output using (out) error using (err)
        rc_i = rc
        call directory here
        do line over err
            out~append(line)
        end
        mine = 0
        do line over out
            parse var line tag rest
            select
                when tag == 'ok' then do
                    total = total + 1; mine = mine + 1
                end
                when tag == 'FAIL' then do
                    total = total + 1; failed = failed + 1
                    say 'FAIL' filespec('Name', ada.i)':' rest
                end
                otherwise if verbose then say '   ' line
            end
        end
        if rc_i \= 0 then do
            failed = failed + 1
            say 'FAIL' filespec('Name', ada.i)': the test program ended with rc' rc_i
        end
        if verbose then say '  ' right(mine, 4) 'assertions in' filespec('Name', ada.i)
    end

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
        mine = 0
        do line over out
            parse var line tag rest
            select
                when tag == 'ok' then do
                    total = total + 1; mine = mine + 1
                end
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
        /* Per program, so that a difference between two platforms can be
           put down to the suite it is in: the whole-repository total tells
           a reader that something differs and not what. */
        if verbose then say '  ' right(mine, 4) 'assertions in' filespec('Name', f.i)
    end
end

if files = 0 then do
    say 'run-tests: the suites hold no test program yet'
    return 2
end
say total 'assertions in' files 'programs,' failed 'failed'
if failed > 0 then return 1
return 0

::requires 'rexxutil' library
