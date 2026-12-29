/* t-generations.rex -- how many generations a library keeps, and what
   replacing a member does to them.

   Shmuel, 28 December 2026: "part of a library definition is how many
   generations to keep". So the number lives in the library's definition, not
   in a member and not in a caller's head: a library told to keep three keeps
   three of every member, and a library told nothing keeps the current copy
   alone -- not some number nobody chose.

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
work = work || sep || 'zos-clones-gens-test'
call cleanUp work
call SysMkDir work
lib = work || sep || 'LIB'
call SysMkDir lib

v1 = work || sep || 'v1.txt'
v2 = work || sep || 'v2.txt'
v3 = work || sep || 'v3.txt'
v4 = work || sep || 'v4.txt'
call writeFile v1, 'first version' || '0A'x
call writeFile v2, 'second version' || '0A'x
call writeFile v3, 'third version' || '0A'x
call writeFile v4, 'fourth version' || '0A'x

/* A library told nothing keeps the current copy alone. */
call run exe, '--add' quoted(lib) 'PROG' quoted(v1)
call run exe, '--replace' quoted(lib) 'PROG' quoted(v2)
out = run(exe, '--generations' quoted(lib) 'PROG')
call check 'a library with no definition keeps no generations', ,
    field(out, 'kept'), '0'
call check 'and says its definition states none', ,
    field(out, 'library-keeps'), '0'
call check 'the current copy is the new one', ,
    run(exe, '--lines' quoted(lib) 'PROG')~caselessPos('second') > 0, .true

/* Told to keep three -- the current copy and two behind it -- the library
   keeps them for every member. */
call cleanUp work
call SysMkDir work
call SysMkDir lib
call writeFile v1, 'first version' || '0A'x
call writeFile v2, 'second version' || '0A'x
call writeFile v3, 'third version' || '0A'x
call writeFile v4, 'fourth version' || '0A'x
call run exe, '--set-library' quoted(lib) 'maxgens=3'
call run exe, '--add' quoted(lib) 'PROG' quoted(v1)
out = run(exe, '--generations' quoted(lib) 'PROG')
call check 'a member just added has no generations yet', field(out, 'kept'), '0'

call run exe, '--replace' quoted(lib) 'PROG' quoted(v2)
out = run(exe, '--generations' quoted(lib) 'PROG')
call check 'replacing once keeps one generation', field(out, 'kept'), '1'
call check 'and generation 1 is what was current', ,
    run(exe, '--generation' quoted(lib) 'PROG 1')~caselessPos('first') > 0, .true

call run exe, '--replace' quoted(lib) 'PROG' quoted(v3)
out = run(exe, '--generations' quoted(lib) 'PROG')
call check 'replacing again keeps two', field(out, 'kept'), '2'
call check 'generation 1 is the copy before this one', ,
    run(exe, '--generation' quoted(lib) 'PROG 1')~caselessPos('second') > 0, .true
call check 'and generation 2 is the one before that', ,
    run(exe, '--generation' quoted(lib) 'PROG 2')~caselessPos('first') > 0, .true

/* Past the number kept, the oldest rolls off: that is what "keep three"
   means, and the library's definition is what says three. */
call run exe, '--replace' quoted(lib) 'PROG' quoted(v4)
out = run(exe, '--generations' quoted(lib) 'PROG')
call check 'the number kept does not grow past the definition', ,
    field(out, 'kept'), '2'
call check 'the oldest has rolled off', ,
    run(exe, '--generation' quoted(lib) 'PROG 1')~caselessPos('third') > 0, .true
call check 'and the one before it moved down', ,
    run(exe, '--generation' quoted(lib) 'PROG 2')~caselessPos('second') > 0, .true
out = run(exe, '--generation' quoted(lib) 'PROG 3')
call check 'a generation past the definition is refused, with the count', ,
    out~caselessPos('generations kept') > 0, .true

/* Recovery: a generation becomes current, and what was current becomes
   generation 1, as ISPF's recovery does. */
call run exe, '--recover' quoted(lib) 'PROG 2'
call check 'a recovered generation is the current copy', ,
    run(exe, '--lines' quoted(lib) 'PROG')~caselessPos('second') > 0, .true
call check 'and what was current became generation 1', ,
    run(exe, '--generation' quoted(lib) 'PROG 1')~caselessPos('fourth') > 0, .true

/* A generation file is not a member: it never shows in the library, and it
   is not refused as a bad name either. */
out = run(exe, '--list' quoted(lib))
call check 'generations do not show as members', ,
    out~caselessPos('.G01') = 0, .true
call check 'and the library still opens cleanly', ,
    out~pos('PROG') > 0, .true

/* Deleting a member takes its generations with it: they are its history. */
call run exe, '--delete' quoted(lib) 'PROG'
call run exe, '--add' quoted(lib) 'PROG' quoted(v1)
out = run(exe, '--generations' quoted(lib) 'PROG')
call check 'a deleted member leaves no generations behind', ,
    field(out, 'kept'), '0'

/* Generations use the library's space, as copies must. */
call cleanUp work
call SysMkDir work
call SysMkDir lib
call writeFile v1, copies('a', 90) || '0A'x
call writeFile v2, copies('b', 90) || '0A'x
/* The volume's units, read rather than stated: a member of a few octets
   occupies a whole cluster, so the member and its generation occupy two. */
geo = run(exe, '--space' quoted(lib))
clusterOctets = field(geo, 'cluster-octets')
if \ clusterOctets~dataType('W') | clusterOctets = 0 then do
    say 'skip: the file system holding' work 'did not say how it allocates'
    call cleanUp work
    return 0
end
call run exe, '--set-library' quoted(lib) ,
    'maxgens=2 allocated=' || (4) 'dirblocks=1'
call run exe, '--add' quoted(lib) 'MEM' quoted(v1)
call run exe, '--replace' quoted(lib) 'MEM' quoted(v2)
space = run(exe, '--space' quoted(lib))
call check 'a generation is a copy, and takes its own cluster', ,
    field(space, 'used'), 2

/* A RECOVERY THAT FAILS LEAVES THE GENERATIONS ALONE (framework.md 8,
   rule 0e). Making a generation current again is not one write: what is
   current goes to generation 1, every older generation moves down a place
   by rename and the oldest rolls off. So it is done on a staged copy of
   the library and put in place at the end, and a refusal leaves the
   library -- content, generations and statistics -- exactly as it was. */
before = run(exe, '--list' quoted(lib))
out = run(exe, '--recover' quoted(lib) 'MEM 9')
call check 'a generation that is not kept is refused', ,
    out~caselessPos('NO_SUCH_GENERATION') > 0, .true
call check 'and the refusal names the library the user named', ,
    out~caselessPos('.staging') = 0, .true
call check 'the generation is still there', ,
    .File~new(lib || .File~separator || 'MEM.G01')~exists, .true
call check 'the statistics are as they were', ,
    run(exe, '--list' quoted(lib)), before
call check 'and no staging library survives', ,
    .File~new(lib || '.staging')~exists, .false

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
