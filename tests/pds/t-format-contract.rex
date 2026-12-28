/* t-format-contract.rex -- what each archive format says it can keep.

   Shmuel, 28 December 2026: "some, e.g., iebcopy, can carry ispf
   statistics, but others, e.g., directory, 7z, cannot. for those formats
   with A support, define mappings."

   So a format answers three things before anything is written into it
   (libraries.ads): whether it keeps ISPF statistics at all, field by field
   how faithfully, and where in the format each statistic goes. This holds
   the two formats that exist to those answers -- a directory whose files are
   the members, which
   keeps every statistic in its entry file, and tar, which keeps none --
   and holds the utility to printing a mapping exactly when there is one.

   The mappings for the formats not yet written are in pds/FORMATS.md.

   Written with LLM assistance from Claude (Opus 5), 28 December 2026.

   Needs build\pds\pdsutil (make pds); the tar cases need tar on PATH and
   are skipped with a message, never silently. */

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
work = work || sep || 'zos-clones-format-test'
call cleanUp work
call SysMkDir work
call SysMkDir work || sep || 'lib'
call writeFile work || sep || 'lib' || sep || 'ALPHA', 'alpha'
call writeFile work || sep || 'lib' || sep || 'BETA', 'beta'

/* A directory whose files are the members. Its statistics live in the entry
   file among the
   members, which is a place of this project's making: anything else
   reading that directory finds none, so the support is by extension and
   not native to the file system. */
out = run(exe, '--format' quoted(work || sep || 'lib'))
call check 'a directory of members is a pds', field(out, 'kind'), 'pds'
call check 'it keeps statistics by an extension of its own', ,
    field(out, 'statistics'), 'by_extension'
call check 'and says where they go', ,
    field(out, 'mapping')~caselessPos('PDSDIR') > 0, .true

/* Field by field, because support is not all or nothing. The entry file is
   text, so nothing is narrowed and nothing is derived. */
fields = 'version-number modification-number created-date changed-date' ,
    'changed-time initial-line-count current-line-count' ,
    'modified-line-count userid'
do i = 1 to words(fields)
    name = word(fields, i)
    call check 'the entry file keeps' name, field(out, name), 'kept'
end

/* tar as tar writes it. The format has no room for a statistic, so the
   utility prints no mapping at all rather than an empty one. */
call SysMkDir work || sep || 'tarsrc'
call writeFile work || sep || 'tarsrc' || sep || 'GAMMA', 'gamma'
tarfile = work || sep || 'bundle.tar'
here = directory()
call directory work || sep || 'tarsrc'
address system 'tar -cf ..' || sep || 'bundle.tar .' ,
    with output stem o. error stem e.
call directory here
if \ .File~new(tarfile)~exists then
    say 'skip: tar did not produce an archive; is tar on PATH?'
else do
    out = run(exe, '--format' quoted(tarfile))
    call check 'a tar is a tar', field(out, 'kind'), 'tar'
    call check 'tar keeps no statistics', field(out, 'statistics'), 'none'
    call check 'so no mapping is printed', ,
        out~caselessPos('mapping') = 0, .true
    call check 'and no field is reported either', ,
        out~caselessPos('version-number') = 0, .true
    call check 'what it cannot hold is still said in words', ,
        field(out, 'cannot-hold')~caselessPos('statistics') > 0, .true
end

call cleanUp work
return 0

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
