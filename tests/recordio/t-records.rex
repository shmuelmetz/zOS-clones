#!/usr/bin/env rexx
/* t-records.rex -- the recio command's own interface: the file it builds,
   what it prints for a member read as records, the hex it prints where no
   code page is given, and what it reports rather than letting the run-time
   report it.

   What a format means, what a record is and is not, and what the service
   refuses is the Record_IO package's, and is tested by
   recordio/tests/t_records.adb, which calls it (framework.md section 8, rule
   13). That suite also covers the rules this one used to state in its
   header: no format and no length guessed, nothing converted without a code
   page, nothing substituted for an octet a page leaves undefined, and padding
   taken from the page rather than from a constant.

   What is left here needs a process, because a member in a file is what recio
   is for.

   Needs build/recordio/recio (make recordio); skipped with a message, never
   silently, where it is not built.

   Written with LLM assistance from Claude (Opus 5), 28 December 2026, and cut
   back to the command's own interface on 30 December.
   License: MIT, with the repository. */

parse source . . myself
suite = .File~new(myself)~parentFile~absolutePath
root  = .File~new(suite)~parentFile~parentFile~absolutePath
sep   = .File~separator
exe   = root || sep || 'build' || sep || 'recordio' || sep || 'recio'
if sep == '\' then exe = exe || '.exe'

if \ .File~new(exe)~exists then do
    say 'skip: build/recordio/recio is not built; run make recordio'
    exit 0
end

work = value('TEMP',, 'ENVIRONMENT')
if work == '' then work = '.'
work = work || sep || 'zos-clones-recordio-test'
call cleanUp work
call SysMkDir work

text = work || sep || 'text.txt'
call writeFile text, 'FIRST RECORD' || '0A'x || 'SECOND RECORD' || '0A'x

/* --build writes a member, and says how many records it wrote. */
fb = work || sep || 'fb80'
out = run(exe, '--build' quoted(fb) '--recfm FB --lrecl 80' ,
    '--codepage 1047 --from' quoted(text))
call check 'the command says what it wrote',,
    out~caselessPos('wrote 2 records') > 0, .true
call check 'and the file it wrote is the records end to end',,
    octetsIn(fb), 160

/* --records prints one line per record: its number, its length and its text.
   The shape of those lines is the command's, not the service's. */
out = run(exe, '--records' quoted(fb) '--recfm FB --lrecl 80 --codepage 1047')
call check 'every record is printed', field(out, 'records'), '2'
call check 'a record line carries its length', recordLength(out, 1), '80'
call check 'and its text', recordText(out, 1)~strip, 'FIRST RECORD'
call check 'and the second as well', recordText(out, 2)~strip, 'SECOND RECORD'

/* Without a code page the text is printed as hex, because octets without a
   code page are octets and this command will not guess one. That is what
   makes the EBCDIC and the X'40' padding visible to a user. */
out = run(exe, '--records' quoted(fb) '--recfm FB --lrecl 80')
call check 'without a code page the octets are shown as octets',,
    recordText(out, 1)~left(12), 'C6C9D9E2E340'
call check 'and the padding is visible in them',,
    recordText(out, 1)~right(20)~verify('40') , 0

/* A member the command cannot read is reported by the command, with its own
   name in front: "raised RECORD_IO.NO_LENGTH" over a user's work is not a
   diagnostic. */
said = run(exe, '--records' quoted(fb) '--recfm FB')
call check 'a read with no record length fails', lastRc \= 0, 1
call check 'and the command reports it itself',,
    said~caselessPos('recio:') > 0, .true
call check 'and the run-time does not report it instead',,
    said~pos('raised RECORD_IO'), 0

/* No arguments is usage and exit 2 (section 7's statuses). */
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

run: procedure expose lastRc
    use strict arg program, arguments = ''
    out = .array~new
    address system '"'program'"' arguments with output using (out) ,
        error using (out)
    lastRc = rc
    all = ''
    do line over out
        all = all || line || '0a'x
    end
    return all

/* "records 2" and the like, from the command's own report. */
field: procedure
    use strict arg text, name
    do line over text~makeArray
        parse var line key rest
        if key~caselessEquals(name) then return strip(rest)
    end
    return ''

/* A record line is "<n> <length> <text>". */
recordLine: procedure
    use strict arg text, number
    do line over text~makeArray
        parse var line n rest
        if n == number then return rest
    end
    return ''

recordLength: procedure
    use strict arg text, number
    parse value recordLine(text, number) with length .
    return strip(length)

recordText: procedure
    use strict arg text, number
    parse value recordLine(text, number) with . body
    return body

quoted: procedure
    use strict arg text
    return '"' || text || '"'

octetsIn: procedure
    use strict arg name
    s = .Stream~new(name)
    s~open('read')
    n = s~chars
    s~close
    return n

writeFile: procedure
    use strict arg name, data
    s = .Stream~new(name)
    s~open('write replace')
    s~charout(data)
    s~close
    return

cleanUp: procedure
    use strict arg dir
    if \ .File~new(dir)~exists then return
    call SysFileTree dir || .File~separator || '*', 'junk.', 'FOS'
    do i = 1 to junk.0
        call SysFileDelete junk.i
    end
    call SysRmDir dir
    return
