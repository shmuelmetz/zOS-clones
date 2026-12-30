#!/usr/bin/env rexx
/* t-codepages.rex -- the cpconv command's own interface: what it prints, the
   file it writes, and how it reports a page it cannot find.

   What the shipped tables say, what an undefined octet answers, and what the
   service refuses is the Code_Pages package's, and is tested by
   codepage/tests/t_codepages.adb, which calls it (framework.md section 8,
   rule 13).

   What is left here needs a process: --convert reads a file and writes a
   file, and a round trip of 256 octets through two pages is exactly the
   thing a user does with the command.

   Needs build/codepage/cpconv (make codepage); skipped with a message, never
   silently, where it is not built.

   Written with LLM assistance from Claude (Opus 5), 27 December 2026, and
   cut back to the command's own interface on 30 December.
   License: MIT, with the repository. */

parse source . . myself
suite = .File~new(myself)~parentFile~absolutePath
root  = .File~new(suite)~parentFile~parentFile~absolutePath
sep   = .File~separator
exe   = root || sep || 'build' || sep || 'codepage' || sep || 'cpconv'
if sep == '\' then exe = exe || '.exe'
tables = root || sep || 'codepage' || sep || 'tables'

if \ .File~new(exe)~exists then do
    say 'skip: build/codepage/cpconv is not built; run make codepage'
    exit 0
end

work = value('TEMP',, 'ENVIRONMENT') || sep || 'zos-clones-cpconv-test'
call SysMkDir work

/* --show prints one line per octet: the octet in hex, and its code point or
   the word undefined. That shape is the command's, not the service's. */
shown = run(exe, '--show 8859-15' quoted(tables))
call check '--show prints a line for every octet', shown~items, 256
parse value shown[1] with first .
call check 'the first line is octet 00', first, '00'
call check 'an octet is written in hex, as the table file writes it',,
    hasLine(shown, 'A4', '20AC'), 1
call check 'and an undefined octet says so, with no substitute',,
    hasLine(run(exe, '--show 8859-8' quoted(tables)), 'A1', 'undefined'), 1

/* Round trip: every octet of a file through EBCDIC 037 to Latin-1 and back
   comes out octet for octet (framework.md section 2: an unchanged file is
   written back unchanged). The file is the point here -- the service's own
   maps are checked in the Ada suite. */
src  = work || sep || 'rt-src.bin'
mid  = work || sep || 'rt-mid.bin'
back = work || sep || 'rt-back.bin'
s = .Stream~new(src)
s~open('write replace')
do b = 0 to 255
    s~charout(d2c(b))
end
s~close
call run exe, '--convert 037 8859-1' quoted(tables) quoted(src) quoted(mid)
call check 'converting a file succeeds', lastRc, 0
call run exe, '--convert 8859-1 037' quoted(tables) quoted(mid) quoted(back)
call check 'and converting it back succeeds', lastRc, 0
call check 'a 256-octet file round trips through 037 and Latin-1 unchanged',,
    octetsOf(src), octetsOf(back)
call check 'and the middle file is not the same octets',,
    octetsOf(src) == octetsOf(mid), 0

/* A page that is not there is reported by the command, with its name, and
   not left to the run-time: "raised CODE_PAGES.NOT_FOUND" over a user's work
   is not a diagnostic. This is what the command adds to the service's
   refusal, so it is tested here. */
missing = run(exe, '--show 9999' quoted(tables))
call check 'a missing table fails', lastRc \= 0, 1
call check 'and the command names itself and the page',,
    pos('cpconv: no table for code page 9999', missing~toString('l', ' ')) > 0, 1
call check 'and the run-time does not report it instead',,
    pos('raised CODE_PAGES', missing~toString('l', ' ')), 0

/* No arguments is usage and exit 2, which section 7's statuses call "the
   program could not do what was asked". */
call run exe, ''
call check 'no arguments is a usage message', lastRc, 2

call cleanUp work
exit 0

/* ------------------------------------------------------------------ */

check: procedure expose failed
    use strict arg what, got, want
    if got == want then do
        say 'ok' what
        return
    end
    say 'FAIL' what '-- got' got', wanted' want
    failed = 1
    return

/* The command's output as an array of lines, and its exit status. */
run: procedure expose lastRc
    use strict arg program, arguments = ''
    out = .array~new
    address system '"'program'"' arguments with output using (out) ,
        error using (out)
    lastRc = rc
    return out

hasLine: procedure
    use strict arg lines, octet, want
    do line over lines
        parse var line b rest
        if b == octet then return (strip(rest) == want)
    end
    return 0

quoted: procedure
    use strict arg text
    return '"' || text || '"'

octetsOf: procedure
    use strict arg name
    s = .Stream~new(name)
    s~open('read')
    data = s~charin(1, s~chars)
    s~close
    return c2x(data)

cleanUp: procedure
    use strict arg dir
    if \ .File~new(dir)~exists then return
    call SysFileTree dir || .File~separator || '*', 'junk.', 'FOS'
    do i = 1 to junk.0
        call SysFileDelete junk.i
    end
    call SysRmDir dir
    return
