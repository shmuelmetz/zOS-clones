/* t-sources.rex -- Shmuel's taxonomy, 27 December 2026:

       source
           member of concatenation
           stream
       concatenation
       library
           iebcopy / pds / gz / tar / zip

   So this holds: a stream is a source on its own and is NOT a library; a
   library comes in kinds (pds and tar so far) and has nothing picked out;
   a concatenation is an ordered list of libraries and is not a library;
   and a source is a member of a concatenation or a stream, nothing else.
   Written with LLM assistance from Claude (Opus 5), 27 December 2026.

   Needs build\pds\pdsutil (make pds) and tar on PATH. A test that needs
   either says so and is skipped with a message, never silently. */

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
work = work || sep || 'zos-clones-sources-test'
call cleanUp work
call SysMkDir work
call SysMkDir work || sep || 'lib'
call SysMkDir work || sep || 'tarsrc'

call writeFile work || sep || 'lib' || sep || 'ALPHA', 'alpha in the library'
call writeFile work || sep || 'lib' || sep || 'BETA', 'beta in the library'
call writeFile work || sep || 'NOTES.TXT', 'a file on its own'
call writeFile work || sep || 'tarsrc' || sep || 'BETA', 'beta in the tar'
call writeFile work || sep || 'tarsrc' || sep || 'GAMMA', 'gamma in the tar'

/* A stream is a source in its own right, and needs no member name: the
   stream is the datum. */
show = run(exe, '--show' quoted(work || sep || 'NOTES.TXT'))
/* Since 27 December 2026 a stream has three kinds, so a plain file read
   with no option is the unsequenced one; t-kinds.rex holds all four. */
call check 'a plain file is an unsequenced stream', field(show, 'kind'), ,
    'unsequenced stream'
call check 'named by the file itself', field(show, 'member'), 'NOTES.TXT'
call check 'a stream knows its length', field(show, 'octets') \== 'unknown', .true
call check 'and it is in no concatenation', show~caselessPos('part ') = 0, .true

/* A stream is not a library, so it cannot be a part of a concatenation.
   The refusal says what it is instead, not what the rule is. */
out = run(exe, '--concat' quoted(work || sep || 'lib'),
    quoted(work || sep || 'NOTES.TXT'))
call check 'a stream is not a library', out~caselessPos('is not a library') > 0, .true

/* A pds is one kind of library, and says it can hold everything the data
   model names. A member of it is read through a concatenation of one
   part, which is what a DD naming one data set is. */
show = run(exe, '--show' quoted(work || sep || 'lib') 'ALPHA')
call check 'a directory is a pds', field(show, 'kind'), 'pds'
call check 'read as part one of a concatenation', field(show, 'part'), '1'
call check 'and holds everything the model names', field(show, 'cannot-hold'), 'nothing'

/* A tar archive, built by tar itself: the members are read from its
   headers, and it says plainly what the format cannot carry. */
tarfile = work || sep || 'bundle.tar'
/* GNU tar reads "C:/..." as a remote host (host:path), so the archive is
   built from relative names with the current directory moved instead. */
here = directory()
call directory work || sep || 'tarsrc'
address system 'tar -cf ..' || sep || 'bundle.tar .' ,
    with output stem out. error stem err.
call directory here
if \ .File~new(tarfile)~exists then
    say 'skip: tar did not produce an archive; is tar on PATH?'
else do
    list = run(exe, '--list' quoted(tarfile))
    call check 'a tar archive lists its members', countLines(list), 2
    show = run(exe, '--show' quoted(tarfile) 'GAMMA')
    call check 'a tar archive is a source of its own kind', field(show, 'kind'), 'tar'
    call check 'it knows a member size', field(show, 'octets') \== 'unknown', .true
    call check 'and says it carries no statistics or code pages', ,
        show~caselessPos('statistics') > 0, .true

    /* A concatenation of libraries of different kinds. The first part
       holding a name wins, as on z/OS, and what the concatenation cannot
       hold is the union of what its parts cannot, named part by part. */
    out = run(exe, '--concat' quoted(work || sep || 'lib') quoted(tarfile))
    call check 'a concatenation takes libraries of different kinds', ,
        field(out, 'parts'), '2'

    /* Space belongs to the parts, not to the chain: each allocates on its
       own volume, in a unit of its own, and a tar allocates nothing of its
       own at all, so the report gives each part's own figures in octets --
       the only unit they share -- and never a total (Shmuel, 28 December
       2026: "it's an allocation and chaining issue, not just quota"). */
    call check 'the archive part allocates nothing of its own', ,
        field(out, 'part 2 space'), 'not modelled'
    call check 'and the chain reports no space of its own', ,
        field(out, 'allocated'), '<no line labelled allocated>'
    call check 'the first part is the pds', field(out, 'part 1'), 'pds'
    call check 'the second is the tar', field(out, 'part 2'), 'tar'
    call check 'ALPHA comes from the pds', memberPart(out, 'ALPHA'), '1'
    call check 'GAMMA comes from the tar', memberPart(out, 'GAMMA'), '2'
    call check 'BETA is in both, and the first part wins', memberPart(out, 'BETA'), '1'
    call check 'a name in two parts is listed once', countStr(out, 'BETA from part'), 1
    call check 'what it cannot hold names the tar', out~caselessPos('tar:') > 0, .true
    /* The cannot-hold line itself, not the whole report: other lines name
       a part's kind too, and a test that searched all of them would fail
       the next time one of them did -- as --concat's new write-to line
       made it fail on 28 December 2026. */
    call check 'but not the pds, which can hold everything', ,
        field(out, 'cannot-hold')~caselessPos('pds:') = 0, .true

    /* A member picked out of the concatenation is held by the part it was
       found in, not by the chain. */
    show = run(exe, '--show' quoted(tarfile) 'GAMMA')
    call check 'a member names the library that holds it', field(show, 'kind'), 'tar'
end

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

/* The value of one labelled line; the label may be two words ("part 1"). */
field: procedure
    use strict arg text, name
    rest = text
    do while rest \== ''
        parse var rest line '0A'x rest
        if line~caselessAbbrev(name) then do
            value = line~substr(name~length + 1)
            return value~strip
        end
    end
    return '<no line labelled' name'>'

/* Which part of a concatenation a member came from. */
memberPart: procedure
    use strict arg text, member
    rest = text
    do while rest \== ''
        parse var rest line '0A'x rest
        parse var line name 'from part' part
        if name~strip == member then return part~strip~word(1)
    end
    return '<' || member 'is not listed>'

countLines: procedure
    use strict arg text
    n = 0
    rest = text
    do while rest \== ''
        parse var rest line '0A'x rest
        if line~strip \== '' then n = n + 1
    end
    return n

countStr: procedure
    use strict arg text, needle
    return text~countStr(needle)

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
