/* t-sources.rex -- the abstract source class and its concrete kinds: a
   directory library, a tar archive, a plain file, and a concatenation of
   any mixture of them.
   Written with LLM assistance from Claude (Opus 5), 27 December 2026.

   Needs build\pds\pdsutil (make pds) and tar on PATH. A test that needs
   either says so and is skipped with a message, never silently. */

repo = '..\..\'
exe = repo'build\pds\pdsutil.exe'
if \ .File~new(exe)~exists then do
    exe = repo'build\pds\pdsutil'
    if \ .File~new(exe)~exists then do
        say 'skip: build\pds\pdsutil is not built; run make pds'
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

/* A plain file is a source: one member, named by the file. */
show = run(exe, '--show' quoted(work || sep || 'NOTES.TXT') 'NOTES.TXT')
call check 'a plain file is a source', field(show, 'kind'), 'file'
call check 'holding the member its name gives', field(show, 'member'), 'NOTES.TXT'
call check 'and it says it cannot hold more than one', ,
    show~caselessPos('more than one member') > 0, .true
list = run(exe, '--list' quoted(work || sep || 'NOTES.TXT'))
call check 'a file lists one member', countLines(list), 1

/* A directory library says it can hold everything the data model names. */
show = run(exe, '--show' quoted(work || sep || 'lib') 'ALPHA')
call check 'a directory is a library', field(show, 'kind'), 'library'
call check 'and holds everything the model names', field(show, 'cannot-hold'), 'nothing'

/* A tar archive, built by tar itself: the members are read from its
   headers, and it says plainly what the format cannot carry. */
tarfile = work || sep || 'bundle.tar'
/* GNU tar reads "C:\..." as a remote host (host:path), so the archive is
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
    call check 'it knows a member size', field(show, 'bytes') \== 'unknown', .true
    call check 'and says it carries no statistics or code pages', ,
        show~caselessPos('statistics') > 0, .true

    /* A concatenation of three different kinds. The first part holding a
       name wins, as on z/OS, and what the concatenation cannot hold is the
       union of what its parts cannot, named part by part. */
    out = run(exe, '--concat' quoted(work || sep || 'lib') quoted(tarfile),
        quoted(work || sep || 'NOTES.TXT'))
    call check 'a concatenation takes parts of three kinds', field(out, 'parts'), '3'
    call check 'the first part is the library', field(out, 'part 1'), 'library'
    call check 'the second is the tar', field(out, 'part 2'), 'tar'
    call check 'the third is the plain file', field(out, 'part 3'), 'file'
    call check 'ALPHA comes from the library', memberPart(out, 'ALPHA'), '1'
    call check 'GAMMA comes from the tar', memberPart(out, 'GAMMA'), '2'
    call check 'the loose file is a part like any other', memberPart(out, 'NOTES.TXT'), '3'
    call check 'BETA is in both, and the first part wins', memberPart(out, 'BETA'), '1'
    call check 'a name in two parts is listed once', countStr(out, 'BETA from part'), 1
    call check 'what it cannot hold names the tar', out~caselessPos('tar:') > 0, .true
    call check 'and the file', out~caselessPos('file:') > 0, .true
    call check 'but not the library, which can hold everything', ,
        out~caselessPos('library:') = 0, .true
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

::requires '..\testlib.cls'
