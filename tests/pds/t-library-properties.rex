/* t-library-properties.rex -- what the LIBRARY carries, and what a member
   name may be.

   Shmuel, 25 December 2026 (the original simulated-PDS todo) and his
   corrections of 28 December:

       Member names may use any Unicode alphanumeric, #, $, @, _
       library carries default record length
       library: generations, statistics
       sequnce #: do you believe in magic?  (a sequence number is recorded,
           in contrast to a physical line number, which is derived)

   Written with LLM assistance from Claude (Opus 5), 28 December 2026.

   Needs build\pds\pdsutil (make pds). */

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
work = value('TEMP',,'ENVIRONMENT')
if work == '' then work = '.'
work = work || sep || 'zos-clones-libprops-test'
call cleanUp work
call SysMkDir work
lib = work || sep || 'LIB'
call SysMkDir lib

call writeFile lib || sep || 'ALPHA', 'alpha' || '0D0A'x
call writeFile lib || sep || 'BET$A#1', 'the mainframe characters' || '0D0A'x
call writeFile lib || sep || 'TAKE_2', 'and the underscore' || '0D0A'x

/* The names rule: Unicode letters and digits, #, $, @, _ and nothing else. */
out = run(exe, '--list' quoted(lib))
call check 'a plain name is a member name', out~pos('ALPHA') > 0, .true
call check 'so is one with $ and #', out~pos('BET$A#1') > 0, .true
call check 'and one with an underscore', out~pos('TAKE_2') > 0, .true

/* A file whose name is not a member name is refused, and the message names
   the character and where it is, not just the rule. */
call writeFile lib || sep || 'HAS SPACE', 'not a member name' || '0D0A'x
out = run(exe, '--list' quoted(lib))
call check 'a name with a space is refused', ,
    out~caselessPos('member name') > 0, .true
call check 'and the character is named', out~pos('U+0020') > 0, .true
call SysFileDelete lib || sep || 'HAS SPACE'

/* The library carries a default record length: a member with no length of
   its own takes the library's, and where neither states one it is not
   known rather than invented. */
call run exe, '--set' quoted(lib) 'ALPHA lrecl=100'
show = run(exe, '--show' quoted(lib) 'ALPHA')
call check 'a member may carry its own record length', ,
    field(show, 'lrecl'), '100'
show = run(exe, '--show' quoted(lib) 'TAKE_2')
call check 'and where it does not, the length is not known', ,
    field(show, 'lrecl'), 'unspecified'

/* The library's own properties: a default record length and how many
   generations it keeps. They are recorded in the entry file's header, so
   they survive a reload, and they read as "unset" where nothing was
   recorded -- "unset" is not a length. */
out = run(exe, '--list' quoted(lib))
call check 'a library with nothing recorded has no default length', ,
    field(out, 'library-lrecl'), 'unset'
call check 'and keeps no stated number of generations', ,
    field(out, 'library-maxgens'), 'unset: the current copy only'

call run exe, '--set-library' quoted(lib) 'lrecl=80 maxgens=3'
out = run(exe, '--list' quoted(lib))
call check 'a library carries a default record length', ,
    field(out, 'library-lrecl'), '80'
call check 'and the generations it keeps', ,
    field(out, 'library-maxgens'), '3'
call check 'and its members are still all there', ,
    out~pos('BET$A#1') > 0, .true

/* A property the version does not know is a complaint, not something to
   pass over: a reader that ignored it would drop what a writer meant. */
/* A header that states the unit, as every header written before 28 December
   2026 does. It is refused rather than read: the sector and the cluster are
   the volume's, and reinterpreting a stated number would charge members by a
   size no device has. The message says so, says what this volume reports,
   and says what to do -- and it runs past 200 characters, which is the whole
   point of the next case. */
old = work || sep || 'OLDHDR'
call SysMkDir old
call writeFile old || sep || 'PDSDIR', 'PDSDIR 1 blocksize=512 allocated=10' || '0D0A'x
refused = run(exe, '--space' quoted(old))
call check 'a header that states the unit is refused', ,
    refused~caselessPos('blocksize') > 0, .true
call check 'the message says what a sector is', ,
    refused~caselessPos('what the device reads and writes') > 0, .true
call check 'and names the unit a library is charged in', ,
    refused~caselessPos('cluster=') > 0, .true

/* A diagnostic arrives whole, however long. An Ada exception message holds
   200 characters here and drops the rest without a word, which cut the tail
   off this very message -- and the tail is where the identifying details sit.
   Shortening the sentence was the bandage; diagnostics.ads is the fix, and
   this is the case that keeps it fixed. A message that silently loses its
   end is worse than a short one, because the reader cannot tell. */
call check 'a diagnostic longer than 200 characters is not cut', ,
    refused~strip~length > 200, .true
call check 'and its last clause is there', ,
    refused~caselessPos('take the word out of the header') > 0, .true

/* The unit travels with the library: it is the cluster of the volume it was
   created on, recorded in the header, and copying the library to a volume
   that allocates otherwise does not recharge its members (Shmuel, 28
   December 2026: "The allocation unit is the cluster size when the library
   was created; it does not change if you copy it to another device"). */
space = run(exe, '--space' quoted(lib))
own = field(space, 'cluster-octets')~word(1)
/* Closed before anything writes the library again: an open read handle on
   PDSDIR stops the rewrite that --set does, and the member statistics then
   quietly fail to appear. */
headerFile = .stream~new(lib || sep || 'PDSDIR')
header = headerFile~arrayIn()[1]
headerFile~close
call check 'the library records the unit it was created with', ,
    header~caselessPos('cluster=' || own) > 0, .true
moved = work || sep || 'MOVED'
call SysMkDir moved
call SysFileTree lib || sep || '*', 'copied.', 'FO'
do i = 1 to copied.0
    call SysFileCopy copied.i, moved || sep || filespec('Name', copied.i)
end
/* What a copy to a volume with larger clusters leaves behind: the same
   files, the same header, the unit the library was created with. */
hdrFile = .stream~new(moved || sep || 'PDSDIR')
headerLines = hdrFile~arrayIn()
hdrFile~close
headerLines[1] = headerLines[1]~changeStr('cluster=' || own, 'cluster=' || (4 * own))
hdrFile~open('write replace')
do line over headerLines
    hdrFile~lineout(line)
end
hdrFile~close
space = run(exe, '--space' quoted(moved))
call check 'a library keeps its own unit on another volume', ,
    field(space, 'cluster-octets')~word(1), 4 * own
call check 'and the report names the volume it is on now', ,
    field(space, 'cluster-octets')~caselessPos('this volume allocates in' own) > 0, ,
    .true

out = run(exe, '--set-library' quoted(lib) 'trackspercyl=15')
call check 'a library property this version does not know is refused', ,
    out~caselessPos('dirblocks and reuse, not') > 0, .true

/* Statistics are per member, in the entry, as before: the library's entry
   file is where both live. */
call run exe, '--set' quoted(lib) 'ALPHA version=1 modified=3 userid=SHMUEL'
show = run(exe, '--show' quoted(lib) 'ALPHA')
call check 'the library keeps the member statistics', ,
    field(show, 'version'), '1'
call check 'including who changed it', field(show, 'userid'), 'SHMUEL'

/* A physical line number is derived and always there; a sequence number is
   recorded, and where none is recorded there is none to show. */
lines = run(exe, '--lines' quoted(lib) 'ALPHA')
call check 'an unnumbered member still has its lines', ,
    lines~caselessPos('alpha') > 0, .true
call check 'and claims no sequence number', ,
    lines~pos('0.000') = 0, .true

/* A member read as records, through the shared record I/O service and the
   code page service: what the entry records is what it is read as, and a
   member with no record format recorded is told what is missing rather than
   read wrongly (framework.md 4.1). */
call run exe, '--set' quoted(lib) 'ALPHA recfm=F lrecl=7 codepage=8859-1'
out = run(exe, '--records' quoted(lib) 'ALPHA')
call check 'a member is read as the records its entry describes', ,
    field(out, 'records'), '1'
call check 'in the code page its entry records', ,
    field(out, 'code-page'), '8859-1'
out = run(exe, '--records' quoted(lib) 'TAKE_2')
call check 'and a member with no record format says what is missing', ,
    out~caselessPos('no record format recorded') > 0, .true

call cleanUp work
return 0

/* ------------------------------------------------------------------ */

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

field: procedure
    use strict arg text, name
    rest = text
    do while rest \== ''
        parse var rest line '0A'x rest
        if line~caselessAbbrev(name) then
            return line~substr(name~length + 1)~strip
    end
    return '<no line labelled' name'>'

cleanUp: procedure
    use strict arg dir
    if .File~new(dir)~exists then do
        call SysFileTree dir || .File~separator || '*', 'found.', 'FOS'
        do i = found.0 to 1 by -1
            call SysFileDelete found.i
        end
        call SysFileTree dir || .File~separator || '*', 'dirs.', 'DOS'
        do i = dirs.0 to 1 by -1
            call SysRmDir dirs.i
        end
        call SysRmDir dir
    end
    return

::requires '../testlib.cls'
