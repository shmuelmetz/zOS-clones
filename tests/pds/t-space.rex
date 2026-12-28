/* t-space.rex -- members added, replaced and deleted, and the space that
   goes with them.

   Shmuel, 25 December 2026 (the original simulated-PDS todo): "data structure
   for deleting/inserting/replacing", "space reuse"; and on 28 December:
   "workspace needed for both ispf and wylbur, but still need space management
   for added/deleted/replaced members". Line operations are the workspace's;
   these, the member-level ones, are the library's.

   The behavior under test is a partitioned data set's: deleting a member
   gives the entry back but not the space, and only a compress reclaims it. A
   library may instead be told to reclaim at once, as a PDSE does.

   Written with LLM assistance from Claude (Opus 5), 28 December 2026.

   Needs build\pds\pdsutil (make pds). */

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
work = work || sep || 'zos-clones-space-test'
call cleanUp work
call SysMkDir work
lib = work || sep || 'LIB'
call SysMkDir lib

/* Four blocks of 100 octets, and a directory of one block. */
call run exe, '--set-library' quoted(lib) 'blocksize=100 allocated=4 dirblocks=1'

small = work || sep || 'small.txt'
call writeFile small, copies('x', 90) || '0A'x        /* 91 octets: 1 block */
big = work || sep || 'big.txt'
call writeFile big, copies('y', 250) || '0A'x         /* 251 octets: 3 blocks */

/* Adding a member charges the space it takes, rounded up to whole blocks. */
call run exe, '--add' quoted(lib) 'ALPHA' quoted(small)
space = run(exe, '--space' quoted(lib))
call check 'a member takes whole blocks', field(space, 'used'), '1'
call check 'and the rest is free', field(space, 'free'), '3'
call check 'the member is in the library', ,
    run(exe, '--list' quoted(lib))~pos('ALPHA') > 0, .true
call check 'with the octets it was given', ,
    field(run(exe, '--show' quoted(lib) 'ALPHA'), 'octets'), '91'

/* Adding the same name again is refused: replacing is a different verb. */
out = run(exe, '--add' quoted(lib) 'ALPHA' quoted(small))
call check 'adding a member that is there is refused', ,
    out~caselessPos('already holds') > 0, .true

/* Deleting gives the entry back but not the space: that is the whole point
   of a compress, and of this simulation. */
call run exe, '--delete' quoted(lib) 'ALPHA'
space = run(exe, '--space' quoted(lib))
call check 'a deleted member leaves the library', field(space, 'members'), '0'
call check 'its space is not used any more', field(space, 'used'), '0'
call check 'but it is wasted, not free', field(space, 'wasted'), '1'
call check 'so the free space is unchanged', field(space, 'free'), '3'

/* A compress reclaims it, as IEBCOPY copying a library to itself does. */
out = run(exe, '--compress' quoted(lib))
call check 'a compress reclaims the waste', out~caselessPos('reclaimed 1') > 0, .true
space = run(exe, '--space' quoted(lib))
call check 'and then nothing is wasted', field(space, 'wasted'), '0'
call check 'and the whole allocation is free', field(space, 'free'), '4'

/* Out of space says what would make room, which is what a user acts on. */
call run exe, '--add' quoted(lib) 'BIG' quoted(big)       /* 3 of 4 blocks */
out = run(exe, '--add' quoted(lib) 'ALSOBIG' quoted(big)) /* 3 more: no room */
call check 'a member that will not fit is refused', ,
    out~caselessPos('needs 3 blocks') > 0, .true
call check 'and the refusal says what is free', ,
    out~caselessPos('1 free') > 0, .true
call check 'the library is left as it was', ,
    run(exe, '--list' quoted(lib))~pos('ALSOBIG') = 0, .true

/* With waste to reclaim, the refusal says a compress would make room. */
call run exe, '--delete' quoted(lib) 'BIG'
call run exe, '--add' quoted(lib) 'SMALL' quoted(small)
out = run(exe, '--add' quoted(lib) 'ALSOBIG' quoted(big))
call check 'a refusal names the compress that would help', ,
    out~caselessPos('a compress would make room') > 0, .true

/* Replacing a member: the old space is left behind under a partitioned
   data set's rules, and is reused at once under a PDSE's. */
call cleanUp work
call SysMkDir work
call SysMkDir lib
call writeFile small, copies('x', 90) || '0A'x
call writeFile big, copies('y', 250) || '0A'x
call run exe, '--set-library' quoted(lib) 'blocksize=100 allocated=6 dirblocks=1'
call run exe, '--add' quoted(lib) 'MEM' quoted(small)
call run exe, '--replace' quoted(lib) 'MEM' quoted(big)
space = run(exe, '--space' quoted(lib))
call check 'a replaced member takes its new space', field(space, 'used'), '3'
call check 'and leaves its old space behind', field(space, 'wasted'), '1'
call check 'the content is the new content', ,
    field(run(exe, '--show' quoted(lib) 'MEM'), 'octets'), '251'

call run exe, '--set-library' quoted(lib) 'reuse=atonce'
call run exe, '--replace' quoted(lib) 'MEM' quoted(small)
space = run(exe, '--space' quoted(lib))
call check 'a library that reuses at once wastes nothing new', ,
    field(space, 'wasted'), '1'              /* the one from before stands */
call check 'and the new copy is all that is used', field(space, 'used'), '1'

/* A directory block holds 256 octets; an entry costs 12, and 30 more where
   the member carries ISPF statistics. So statistics cost members. */
call run exe, '--set-library' quoted(lib) 'dirblocks=1'
out = run(exe, '--space' quoted(lib))
call check 'the directory is counted in octets', ,
    field(out, 'dir-octets')~word(3), '256'

/* Space is simulated only where the library states both numbers. */
plain = work || sep || 'PLAIN'
call SysMkDir plain
call run exe, '--add' quoted(plain) 'ONE' quoted(small)
out = run(exe, '--space' quoted(plain))
call check 'a library that states no space has none simulated', ,
    out~caselessPos('not modelled') > 0, .true
call check 'and adding to it is not refused', ,
    run(exe, '--list' quoted(plain))~pos('ONE') > 0, .true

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

::requires '..\testlib.cls'
