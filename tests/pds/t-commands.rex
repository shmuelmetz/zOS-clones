/* t-commands.rex -- creating a library, copying one, converting one, and
   listing what is in it.

   Shmuel, 28 December 2026, asked for four things:

       1. create pds
       2. copy pds, linearizing runs of clusters
       3. copy from one archive format to another
       4. list

   --create makes a library and states what it carries; --copy does 2 and 3
   alike, because the source is read through the abstract class and may be of
   any kind the utility opens, and every member is written once, in one run,
   so a copy starts with no waste whatever the source had; --list shows what
   the original's member list shows.

   What this holds them to: the fields a library carries survive a create and
   a copy; a member's statistics survive a copy between formats that keep them
   and are reported as absent where the source has none; waste in the source
   is gone in the copy; and a copy into a library that already exists does not
   touch that library's own space.

   Written with LLM assistance from Claude (Opus 5), 28 December 2026.

   Needs build\pds\pdsutil (make pds); the tar case needs tar on PATH and is
   skipped with a message, never silently. */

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
work = work || sep || 'zos-clones-commands-test'
call cleanUp work
call SysMkDir work

lib = work || sep || 'MYLIB'
call writeFile work || sep || 'a.txt', 'alpha one' || '0A'x || 'alpha two'
call writeFile work || sep || 'a2.txt', 'alpha 1' || '0A'x || 'alpha 2' ,
    || '0A'x || 'alpha 3'
call writeFile work || sep || 'b.txt', 'beta'

/* 1. CREATE. A library is a directory and an entry file, and what the
   library itself carries is stated when it is made. */
out = run(exe, '--create' quoted(lib) 'lrecl=80 maxgens=2 reuse=compress')
call check 'create makes a library', field(out, 'created') \== '', .true
call check 'and it is a pds', field(out, 'kind'), 'pds'
call check 'with nothing in it yet', field(out, 'members'), '0'
call check 'the directory is there', .File~new(lib)~exists, .true

out = run(exe, '--list' quoted(lib))
call check 'the library carries the record length it was given', ,
    field(out, 'library-lrecl'), '80'
call check 'and the generations it was told to keep', ,
    field(out, 'library-maxgens'), '2'

/* Creating over something that is already there is refused, rather than
   writing an entry file into somebody's directory. */
out = run(exe, '--create' quoted(lib))
call check 'creating over an existing path is refused', ,
    out~caselessPos('exists already') > 0, .true

/* 2. COPY, LINEARIZING. Two members, then a replacement, which under the
   original's own reuse policy leaves the old copy as waste until a
   compress. The copy is written member by member, so it starts clean. */
call run exe, '--add' quoted(lib) 'ALPHA' quoted(work || sep || 'a.txt')
call run exe, '--add' quoted(lib) 'BETA' quoted(work || sep || 'b.txt')
call run exe, '--set' quoted(lib) 'ALPHA version=2 modification=7' ,
    '"changed=2026-12-28 10:00:00" userid=SHMUEL'
call run exe, '--set-library' quoted(lib) 'allocated=8 dirblocks=2'
call run exe, '--replace' quoted(lib) 'ALPHA' quoted(work || sep || 'a2.txt')

space = run(exe, '--space' quoted(lib))
call check 'replacing a member leaves waste under the compress policy', ,
    field(space, 'wasted'), '1'

copy = work || sep || 'COPYLIB'
out = run(exe, '--copy' quoted(lib) quoted(copy))
call check 'the copy names both kinds', field(out, 'from')~pos('(pds)') > 0, .true
call check 'and says it created the target', ,
    field(out, 'to')~pos('created') > 0, .true
call check 'every member came across', field(out, 'members'), '2'
call check 'each in one run', field(out, 'runs')~word(1)~strip('T', ':'), '2'
call check 'the waste the source had is named', ,
    field(out, 'waste-before')~word(1), '1'
call check 'and the copy has none', field(out, 'waste-after')~word(1), '0'
call check 'the library definition travels with it', ,
    field(out, 'definition')~caselessPos('carried') > 0, .true

after = run(exe, '--space' quoted(copy))
call check 'the copy really has no waste', field(after, 'wasted'), '0'
call check 'and carries the allocation it was copied from', ,
    field(after, 'allocated'), '8'

list = run(exe, '--list' quoted(copy))
call check 'the copy carries the record length', ,
    field(list, 'library-lrecl'), '80'
call check 'and the generations kept', field(list, 'library-maxgens'), '2'

/* 4. LIST. A member with statistics shows what the original's member list
   shows; one without says so rather than showing zeros. */
call check 'a member with statistics shows its level', ,
    field(list, 'ALPHA')~word(1), '2.7'
call check 'and when it was changed', ,
    field(list, 'ALPHA')~caselessPos('2026-12-28') > 0, .true
call check 'and who changed it', ,
    field(list, 'ALPHA')~caselessPos('SHMUEL') > 0, .true
call check 'a member with none says no-stats', ,
    field(list, 'BETA'), 'no-stats'

/* The allocation is the VOLUME's unit, not the library's property, so it is
   restated and not carried (Shmuel, 28 December 2026: "a copy to a new pds
   should use the target volume's geometry, not take it from the source").
   A library created on a volume that allocates in 512 octets states its own
   unit in its entry file, which is how one arrives here from elsewhere; the
   copy must hold the same ROOM in the clusters of the volume it lands on. */
hdr = work || sep || 'FROM512'
call SysMkDir hdr
call writeFile hdr || sep || 'PDSDIR', ,
    'PDSDIR 2 lrecl=80 cluster=512 allocated=64 dirblocks=2' || '0A'x ,
    || '# member|version|modification|created|changed|initial|current' ,
    || '|modified|userid|recfm|lrecl|codepage|codepage-origin|numbering' ,
    || '0A'x || 'GAMMA|.|.|.|.|.|.|.|.|.|.|.|.|none'
call writeFile hdr || sep || 'GAMMA', 'gamma'

space = run(exe, '--space' quoted(hdr))
call check 'a library keeps the unit it was created with', ,
    field(space, 'cluster-octets')~word(1), '512'
call check 'and the allocation counted in it', field(space, 'allocated'), '64'

restated = work || sep || 'RESTATED'
out = run(exe, '--copy' quoted(hdr) quoted(restated))
call check 'the copy takes its geometry from the volume it is on', ,
    field(out, 'geometry')~word(1) \== '512', .true
call check 'and restates the room rather than the number', ,
    field(out, 'allocation')~caselessPos('restated') > 0, .true

space = run(exe, '--space' quoted(restated))
here512 = field(out, 'geometry')~word(1)
call check 'the room is the same in octets', ,
    field(space, 'allocated') * here512, 64 * 512
call check 'and the copy allocates in the unit of its own volume', ,
    field(space, 'cluster-octets')~word(1), here512

/* A copy into a library that is already there leaves that library's own
   space alone: an allocation is somebody's choice, not a copy's. */
other = work || sep || 'OTHER'
call run exe, '--create' quoted(other) 'allocated=20'
out = run(exe, '--copy' quoted(lib) quoted(other))
call check 'a copy into an existing library keeps its space', ,
    field(out, 'allocation')~caselessPos('untouched') > 0, .true

/* Least astonishment, twice over. A library that is already there is
   somebody's: copying members into it does not change its record length,
   the generations it keeps or how it reuses space. And because such a copy
   MERGES, as the original's own utility does, it says what it added and
   what it replaced instead of leaving that to be discovered in a listing. */
call check 'and keeps its own definition too', ,
    field(out, 'definition')~caselessPos('untouched') > 0, .true
kept = run(exe, '--list' quoted(other))
call check 'its record length is unchanged', ,
    field(kept, 'library-lrecl'), 'unset'

merged = work || sep || 'MERGED'
call run exe, '--create' quoted(merged) 'lrecl=133'
call run exe, '--add' quoted(merged) 'ALPHA' quoted(work || sep || 'b.txt')
out = run(exe, '--copy' quoted(lib) quoted(merged))
call check 'a merge says what it added', ,
    field(out, 'members')~caselessPos('1 added') > 0, .true
call check 'and what it replaced', ,
    field(out, 'members')~caselessPos('1 replaced') > 0, .true
kept = run(exe, '--list' quoted(merged))
call check 'without taking over the record length', ,
    field(kept, 'library-lrecl'), '133' 
after = run(exe, '--space' quoted(other))
call check 'so its allocation is untouched', field(after, 'allocated'), '20'

/* A COMMAND THAT FAILS CHANGES NOTHING. The copy is built in a staging
   library beside the target and put in place only when every member has
   been written, so a copy that runs out of space in the middle leaves no
   half library: no target where there was none, and an untouched library
   where there was one. */
call run exe, '--create' quoted(work || sep || 'TIGHT') 'lrecl=80'
call run exe, '--add' quoted(work || sep || 'TIGHT') 'ALPHA' ,
    quoted(work || sep || 'a.txt')
call run exe, '--add' quoted(work || sep || 'TIGHT') 'BETA' ,
    quoted(work || sep || 'b.txt')
call run exe, '--set-library' quoted(work || sep || 'TIGHT') 'allocated=1'

out = run(exe, '--copy' quoted(work || sep || 'TIGHT') ,
    quoted(work || sep || 'NEVER'))
call check 'a copy that runs out of space says so', ,
    out~caselessPos('OUT_OF_SPACE') > 0, .true
call check 'and leaves no library behind', ,
    .File~new(work || sep || 'NEVER')~exists, .false
call check 'and no staging library either', ,
    .File~new(work || sep || 'NEVER.copying')~exists, .false

/* The same failure into a library that already holds a member: the library
   keeps its member and its own record length, and the copy is gone. */
keep = work || sep || 'KEEP'
call run exe, '--create' quoted(keep) 'lrecl=133'
call run exe, '--add' quoted(keep) 'OLD' quoted(work || sep || 'b.txt')
call run exe, '--set-library' quoted(keep) 'allocated=1'
out = run(exe, '--copy' quoted(work || sep || 'TIGHT') quoted(keep))
call check 'a failed merge says why', out~caselessPos('OUT_OF_SPACE') > 0, .true
kept = run(exe, '--list' quoted(keep))
call check 'the library still has its own member', ,
    kept~caselessPos('OLD') > 0, .true
call check 'and nothing of the copy', kept~caselessPos('ALPHA') = 0, .true
call check 'and its own record length', field(kept, 'library-lrecl'), '133'
call check 'and the staging library is gone', ,
    .File~new(keep || '.copying')~exists, .false

/* A create that is refused leaves no empty library: the directory this
   command made goes with the failure. */
out = run(exe, '--create' quoted(work || sep || 'NOFIELD') 'nosuchfield=3')
call check 'an unknown field is refused', ,
    out~caselessPos('a library carries') > 0, .true
call check 'and the directory does not survive the refusal', ,
    .File~new(work || sep || 'NOFIELD')~exists, .false

/* 3. COPY FROM ONE FORMAT TO ANOTHER. The same command: the source is read
   through the abstract class, so a tar comes in the same way a library
   does, and what the format cannot carry is reported rather than invented. */
call SysMkDir work || sep || 'tarsrc'
call writeFile work || sep || 'tarsrc' || sep || 'GAMMA', 'gamma'
call writeFile work || sep || 'tarsrc' || sep || 'DELTA', 'delta'
tarfile = work || sep || 'bundle.tar'
here = directory()
call directory work || sep || 'tarsrc'
address system 'tar -cf ..' || sep || 'bundle.tar .' ,
    with output stem o. error stem e.
call directory here
if \ .File~new(tarfile)~exists then
    say 'skip: tar did not produce an archive; is tar on PATH?'
else do
    fromtar = work || sep || 'FROMTAR'
    out = run(exe, '--copy' quoted(tarfile) quoted(fromtar))
    call check 'a tar is copied into a library', field(out, 'members'), '2'
    call check 'the report names the source format', ,
        field(out, 'from')~pos('(tar)') > 0, .true
    call check 'a tar states no library definition', ,
        field(out, 'definition')~caselessPos('states none') > 0, .true
    call check 'and has no statistics to carry', ,
        field(out, 'statistics')~caselessPos('none in the source') > 0, .true
    list = run(exe, '--list' quoted(fromtar))
    call check 'the members arrived', list~caselessPos('GAMMA') > 0, .true
    call check 'both of them', list~caselessPos('DELTA') > 0, .true
end

call cleanUp work
return 0

/* ------------------------------------------------------------------ */

quoted: procedure
    return '"' || arg(1) || '"'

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

writeFile: procedure
    use strict arg name, text
    stream = .Stream~new(name)
    stream~open('write replace')
    stream~charout(text || '0A'x)
    stream~close
    return

field: procedure
    use strict arg text, name
    rest = text
    do while rest \== ''
        parse var rest line '0A'x rest
        if line~strip~caselessAbbrev(name) then
            return line~strip~substr(name~length + 1)~strip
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
