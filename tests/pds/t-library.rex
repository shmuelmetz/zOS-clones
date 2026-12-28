/* t-library.rex -- the simulated partitioned data set: members, the
   directory entry file, caseless names, and what "not known" means.
   Written with LLM assistance from Claude (Opus 5), 27 December 2026.

   Needs build\pds\pdsutil (make pds). A test that needs a build says so
   and is skipped with a message, never silently. */

repo = path('..', '..')
exe = path(repo, 'build', 'pds', 'pdsutil.exe')
if \ .File~new(exe)~exists then do
    exe = path(repo, 'build', 'pds', 'pdsutil')
    if \ .File~new(exe)~exists then do
        say 'skip: build/pds/pdsutil is not built; run make pds'
        return 0
    end
end

sep = .File~separator
lib = value('TEMP',,'ENVIRONMENT')
if lib == '' then lib = '.'
lib = lib || sep || 'zos-clones-pds-test'
call cleanUp lib
call SysMkDir lib

/* Three members, made as plain files: this is what a user copying files
   into a directory gives us (framework.md 4.1). */
call writeFile lib || sep || 'ALPHA', 'first'
call writeFile lib || sep || 'Beta', 'second'
call writeFile lib || sep || 'GAMMA', 'third'

list = run(exe, '--list' quoted(lib))
call check 'a directory with no entry file is a library', list~words > 0, .true
names = .set~new
do while list \== ''
    parse var list line '0A'x list
    parse var line name rest
    /* --list opens with what the library itself carries; the members
       follow. */
    if name \== '' & \ name~caselessAbbrev('library-') then
        names~put(name~upper)
end
call check 'ALPHA is a member', names~hasIndex('ALPHA'), .true
call check 'Beta is a member', names~hasIndex('BETA'), .true
call check 'GAMMA is a member', names~hasIndex('GAMMA'), .true
call check 'the library holds exactly three members', names~items, 3

/* A member with no statistics is not an error, and its fields are unknown
   rather than zero. */
show = run(exe, '--show' quoted(lib) 'ALPHA')
call check 'a file copied in has no statistics', field(show, 'statistics'), 'none'
call check 'its version is unknown, not zero', field(show, 'version'), 'unknown'
call check 'its line count is unknown, not zero', field(show, 'current'), 'unknown'
call check 'its record format is unspecified', field(show, 'recfm'), 'unspecified'
call check 'its code page is unset', field(show, 'codepage'), 'unset'

/* Setting statistics writes the entry file, and they come back. */
args = '--set' quoted(lib) 'ALPHA version=1 modification=7' ,
       || ' current=42 initial=40 modified=2 userid=SHMUEL recfm=F lrecl=80' ,
       || ' changed="2026-12-27 18:30:00"'
call run exe, args
entry = lib || sep || 'PDSDIR'
call check 'the directory entry file is written', .File~new(entry)~exists, .true
show = run(exe, '--show' quoted(lib) 'ALPHA')
call check 'the version survives a rewrite', field(show, 'version'), '1'
call check 'so does the modification level', field(show, 'modification'), '7'
call check 'so does the line count', field(show, 'current'), '42'
call check 'so does the userid', field(show, 'userid'), 'SHMUEL'
call check 'so does the record format', field(show, 'recfm'), 'F'
call check 'so does the record length', field(show, 'lrecl'), '80'
call check 'the member now has statistics', field(show, 'statistics'), 'yes'
call check 'a field never set stays unknown', field(show, 'created'), 'unknown'

/* The entry file names only the member it was told about, and the other
   two are still members. */
list = run(exe, '--list' quoted(lib))
call check 'the other members are untouched', list~countStr('no-stats'), 2
call check 'and the one set has statistics', list~countStr(' stats'), 1

/* Names are matched caselessly, and the case the user gave is kept. */
show = run(exe, '--show' quoted(lib) 'alpha')
call check 'a member is found caselessly', field(show, 'version'), '1'
call check 'the case the user gave is what is reported', field(show, 'member'), 'ALPHA'
show = run(exe, '--show' quoted(lib) 'bETA')
call check 'and that holds for mixed case on disk', field(show, 'member'), 'Beta'

/* A code page set by hand is recorded; one applied as the default says so,
   because a later correction has to know which it is (framework.md 4.1). */
call run exe, '--set' quoted(lib) 'Beta codepage=1047'
show = run(exe, '--show' quoted(lib) 'Beta')
call check 'the code page is kept', field(show, 'codepage'), '1047'
call check 'and is marked as recorded', field(show, 'codepage-origin'), 'recorded'
call run exe, '--set' quoted(lib) 'GAMMA codepage=037 codepage-origin=default'
show = run(exe, '--show' quoted(lib) 'GAMMA')
call check 'a default code page is marked as the default', field(show, 'codepage-origin'), 'default'

/* A member the library does not hold is an error that names it. */
parse value runWithRc(exe, '--show' quoted(lib) 'NOSUCH') with rc '0A'x text
call check 'asking for a member that is not there fails', rc \== 0, .true
call check 'and the message names the member', text~caselessPos('NOSUCH') > 0, .true

/* A directory entry file that cannot be understood is reported with the
   line number, not guessed at. */
call writeFile entry, 'PDSDIR 1' || '0A'x || 'ALPHA|notanumber|1|.|.|.|.|.|.|.|.|.|.'
parse value runWithRc(exe, '--list' quoted(lib)) with rc '0A'x text
call check 'a malformed entry file fails', rc \== 0, .true
call check 'and the message gives the line number', text~pos('line 2') > 0, .true
call check 'and names what was wrong', text~pos('notanumber') > 0, .true

/* The malformed entry file above is still there: take it away, so what
   follows tests attributes rather than that fault again. */
call SysFileDelete entry

/* A member's own extended attribute: how a member carried in on its own
   keeps the code page it knew (framework.md 4.1). Extended attributes are a
   property of the file system, so the program is asked whether this one has
   them, and the tests that need them are skipped with a message if not. */
call writeFile lib || sep || 'DELTA', 'fourth'
if attributeWritten(lib || sep || 'DELTA', '1047') then do
    show = run(exe, '--show' quoted(lib) 'DELTA')
    call check 'a loose member keeps its code page', field(show, 'codepage'), '1047'
    call check 'and says the attribute is where it came from', field(show, 'codepage-origin'), 'attribute'
    call check 'with no disagreement to report', field(show, 'codepage-conflict'), 'no'

    /* The entry file and the attribute disagreeing: the entry file wins and
       the disagreement is reported, never resolved silently. */
    call run exe, '--set' quoted(lib) 'DELTA codepage=037'
    if \ attributeWritten(lib || sep || 'DELTA', '1047') then
        say 'skip: the attribute could not be rewritten'
    show = run(exe, '--show' quoted(lib) 'DELTA')
    call check 'the entry file wins over the attribute', field(show, 'codepage'), '037'
    call check 'and the disagreement is reported', field(show, 'codepage-conflict'), 'yes'
    call check 'with the attribute value shown too', field(show, 'attribute-page'), '1047'
end
else
    say 'skip: this file system carries no extended attributes'

call cleanUp lib
return 0

/* ------------------------------------------------------------------ */

/* Write a member's code page attribute, and say whether it took. The test
   does its own writing, because the program under test only reads: a file
   system that carries no attributes makes this return .false and the tests
   that need one are skipped. */
/* Write a member's code page as an extended attribute, the way the file
   system in front of us keeps one, and report whether it is really there.

   Each platform has its own: Windows an alternate data stream named on the
   file, POSIX a user.* attribute reached with setfattr. The two are not
   interchangeable, and the Windows form is not merely unavailable on POSIX
   -- it is worse than that. A colon is a legal character in a POSIX file
   name, so "DELTA:zosclones.codepage" opened there creates an ordinary file
   of that name, writes to it and reads it back: the fixture reported success
   while the library, looking for an attribute, found none, and six tests
   failed for a reason that had nothing to do with the library (Shmuel, 28
   December 2026: "windoze is not the only platform"). A fixture that cannot
   write the attribute must say so, so that the tests needing it are skipped
   rather than failed. */
attributeWritten: procedure
    use strict arg path, value
    if .File~separator == '\' then return adsWritten(path, value)
    return xattrWritten(path, value)

adsWritten: procedure
    use strict arg path, value
    name = path':zosclones.codepage'       /* an NTFS alternate data stream */
    signal on any name noAttribute
    s = .Stream~new(name)
    if s~open('write replace') \== 'READY:' then return .false
    s~charout(value)
    s~close
    r = .Stream~new(name)
    if r~open('read') \== 'READY:' then return .false
    back = r~charin(1, value~length)
    r~close
    return back == value
noAttribute:
    return .false

xattrWritten: procedure
    use strict arg path, value
    out = .array~new
    address system 'setfattr -n user.zosclones.codepage -v' value quoted(path) ,
        with output using (out) error using (out)
    if rc \= 0 then return .false
    back = .array~new
    address system 'getfattr -n user.zosclones.codepage --only-values' quoted(path) ,
        with output using (back) error using (back)
    if rc \= 0 then return .false
    if back~items = 0 then return .false
    return back[1]~strip == value

quoted: procedure
    return '"' || arg(1) || '"'

writeFile: procedure
    use strict arg path, text
    s = .Stream~new(path)
    s~open('write replace')
    s~charout(text)
    s~close
    return

run: procedure
    use strict arg exe, args
    out = .array~new
    err = .array~new
    address system '"'exe'"' args with output using (out) error using (err)
    text = ''
    do line over out
        text = text || line || '0A'x
    end
    do line over err
        text = text || line || '0A'x
    end
    return text

runWithRc: procedure
    use strict arg exe, args
    out = .array~new
    err = .array~new
    address system '"'exe'"' args with output using (out) error using (err)
    code = rc
    text = ''
    do line over out
        text = text || line || '0A'x
    end
    do line over err
        text = text || line || '0A'x
    end
    return code || '0A'x || text

/* The value of one labelled line of --show output. */
field: procedure
    use strict arg text, name
    rest = text
    do while rest \== ''
        parse var rest line '0A'x rest
        parse var line label value
        if label == name then return value~strip
    end
    return '<no line labelled' name'>'

cleanUp: procedure
    use strict arg dir
    if .File~new(dir)~exists then do
        call SysFileTree dir || .File~separator || '*', 'found.', 'FO'
        do i = 1 to found.0
            call SysFileDelete found.i
        end
        call SysRmDir dir
    end
    return

::requires '../testlib.cls'
