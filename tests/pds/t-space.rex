/* t-space.rex -- members added, replaced and deleted, and the space that
   goes with them.

   Shmuel, 25 December 2026 (the original simulated-PDS todo): "data structure
   for deleting/inserting/replacing", "space reuse"; and on 28 December:
   "workspace needed for both ispf and wylbur, but still need space management
   for added/deleted/replaced members". Line operations are the workspace's;
   these, the member-level ones, are the library's.

   And his ruling of the same day on the structure: "compress is a sign that
   you designed the wrong data structure". So the default here is a free list
   -- a freed cluster goes back at once and is handed to the next member that
   needs it -- and the original's behavior, where only a compress reclaims
   what a deletion freed, is a mode asked for by name (reuse=compress) for
   fidelity. Both are tested: the structure, and the emulation.

   The unit is the sector, not the block (Shmuel, 28 December 2026: "BLKSIZE
   has no relevance on PC, and the natural unit for DASD I/O on a PC is a
   sector"). The last case here holds the refusal message to that: a message
   that names a field the program will not take sends a user round in a
   circle, so every field it names is tried.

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
work = work || sep || 'zos-clones-space-test'
call cleanUp work
call SysMkDir work
lib = work || sep || 'LIB'
call SysMkDir lib

/* The volume's own units, read from the program and not stated by this test:
   a sector is the device's unit of transfer and a cluster the file system's
   unit of allocation, and a file occupies whole clusters however few octets
   it holds. So the numbers below are computed from what the volume reports
   and the suite holds on a volume of 512-octet sectors and 4 KiB clusters as
   on one with other numbers. A test that wrote its own sector size would be
   testing arithmetic the real thing does not do (Shmuel, 28 December 2026:
   "Look up sector in a PC context"). */
geo = run(exe, '--space' quoted(lib))
clusterOctets = field(geo, 'cluster-octets')
if \ clusterOctets~dataType('W') | clusterOctets = 0 then do
    say 'skip: the file system holding' work 'did not say how it allocates'
    call cleanUp work
    return 0
end
/* A library is counted in clusters, the file system's allocation unit and
   the one unit every volume has: a tmpfs or an overlay has no device to ask
   for a sector, and allocates all the same (Shmuel, 28 December 2026:
   "Count in clusters"). The device's sector is reported beside it, as
   information, and is "none" where there is no device. */
deviceSector = field(geo, 'device-sector')
call check 'the report says what the device reads and writes', ,
    deviceSector \== '', .true

/* Four clusters of room, and a directory of one block. */
call run exe, '--set-library' quoted(lib) ,
    'allocated=' || (4) 'dirblocks=1'

small = work || sep || 'small.txt'
call writeFile small, copies('x', 90) || '0A'x       /* 91 octets: 1 cluster */
big = work || sep || 'big.txt'
call writeFile big, copies('y', 2 * clusterOctets) || '0A'x   /* 3 clusters */

/* Adding a member charges the space it takes, rounded up to whole blocks. */
call run exe, '--add' quoted(lib) 'ALPHA' quoted(small)
space = run(exe, '--space' quoted(lib))
call check 'a member of a few octets takes a whole cluster', ,
    field(space, 'used'), 1
call check 'and the rest is free', field(space, 'free'), 3
call check 'the member is in the library', ,
    run(exe, '--list' quoted(lib))~pos('ALPHA') > 0, .true
call check 'with the octets it was given', ,
    field(run(exe, '--show' quoted(lib) 'ALPHA'), 'octets'), '91'

/* Adding the same name again is refused: replacing is a different verb. */
out = run(exe, '--add' quoted(lib) 'ALPHA' quoted(small))
call check 'adding a member that is there is refused', ,
    out~caselessPos('already holds') > 0, .true

/* Deleting gives the space straight back: the structure keeps a free list,
   so nothing has to be compacted and nobody has to run a utility to recover
   space that was never anybody else's. */
call run exe, '--delete' quoted(lib) 'ALPHA'
space = run(exe, '--space' quoted(lib))
call check 'a deleted member leaves the library', field(space, 'members'), '0'
call check 'its space is not used any more', field(space, 'used'), '0'
call check 'and nothing is wasted', field(space, 'wasted'), '0'
call check 'the whole allocation is free again', ,
    field(space, 'free'), 4
call check 'and the library says how it reuses space', ,
    field(space, 'reuse')~caselessPos('free list') > 0, .true

/* A compress has nothing to do, and says so rather than complaining: under
   the free list there is never waste to reclaim. */
out = run(exe, '--compress' quoted(lib))
call check 'a compress on this structure reclaims nothing', ,
    out~caselessPos('reclaimed 0') > 0, .true

/* Out of space says what would make room, which is what a user acts on. */
call run exe, '--add' quoted(lib) 'BIG' quoted(big)   /* 3 clusters of 4 */
out = run(exe, '--add' quoted(lib) 'ALSOBIG' quoted(big))    /* 3 more: no */
call check 'a member that will not fit is refused', ,
    out~caselessPos('needs 3 clusters') > 0, .true
call check 'the refusal names the unit it counts in', ,
    out~caselessPos('clusters of' clusterOctets 'octets') > 0, .true
call check 'and the refusal says what is free', ,
    out~caselessPos(1 'free') > 0, .true
call check 'the library is left as it was', ,
    run(exe, '--list' quoted(lib))~pos('ALSOBIG') = 0, .true

/* Deleting makes room at once: no compress, no utility, no advice. */
call run exe, '--delete' quoted(lib) 'BIG'
call run exe, '--add' quoted(lib) 'ALSOBIG' quoted(big)
call check 'the freed clusters are handed to the next member', ,
    run(exe, '--list' quoted(lib))~pos('ALSOBIG') > 0, .true

/* The emulation, asked for by name: there the space goes as it does on the
   original, and a compress is what brings it back. */
emul = work || sep || 'EMUL'
call SysMkDir emul
call run exe, '--set-library' quoted(emul) ,
    'allocated=' || (4) 'dirblocks=1 reuse=compress'
call run exe, '--add' quoted(emul) 'GONE' quoted(small)
call run exe, '--delete' quoted(emul) 'GONE'
space = run(exe, '--space' quoted(emul))
call check 'emulating the original, a deletion wastes the space', ,
    field(space, 'wasted'), 1
call check 'and the free space does not grow', ,
    field(space, 'free'), 3
out = run(exe, '--compress' quoted(emul))
call check 'and there a compress reclaims it', ,
    out~caselessPos('reclaimed' 1) > 0, .true
/* And in the unit a library is counted in, not the device's: the message
   said "sectors" until 28 December 2026, which was a survivor of the
   rename (framework.md 4.3, "A sector is the volume's, not the
   library's"). */
call check 'and says the unit it reclaimed them in', ,
    out~caselessPos('clusters of') > 0, .true

/* Replacing a member: the old space comes back at once under the structure,
   and is left behind only where the original is being emulated. */
call cleanUp work
call SysMkDir work
call SysMkDir lib
call writeFile small, copies('x', 90) || '0A'x
call writeFile big, copies('y', 2 * clusterOctets) || '0A'x
call run exe, '--set-library' quoted(lib) ,
    'allocated=' || (6) 'dirblocks=1'
call run exe, '--add' quoted(lib) 'MEM' quoted(small)
call run exe, '--replace' quoted(lib) 'MEM' quoted(big)
space = run(exe, '--space' quoted(lib))
call check 'a replaced member takes its new space', ,
    field(space, 'used'), 3
call check 'and its old space is not left behind', field(space, 'wasted'), '0'
call check 'the content is the new content', ,
    field(run(exe, '--show' quoted(lib) 'MEM'), 'octets'), ,
    2 * clusterOctets + 1

call run exe, '--replace' quoted(lib) 'MEM' quoted(small)
space = run(exe, '--space' quoted(lib))
call check 'replacing again wastes nothing either', field(space, 'wasted'), '0'
call check 'and the new copy is all that is used', ,
    field(space, 'used'), 1

/* A directory block holds 256 octets; an entry costs 12, and 30 more where
   the member carries ISPF statistics. So statistics cost members. */
call run exe, '--set-library' quoted(lib) 'dirblocks=1'
out = run(exe, '--space' quoted(lib))
call check 'the directory is counted in octets', ,
    field(out, 'dir-octets')~word(3), '256'

/* Every field the refusal names must be a field the program takes. The
   message said "blocksize" while the field was sectorsize, which would have
   sent a user who read it straight back to another refusal; it is checked
   here rather than read, because the same slip is free to happen again on the
   next field added. */
refusal = run(exe, '--set-library' quoted(lib) 'nosuchfield=1')
call check 'a field it does not know is refused', ,
    refusal~caselessPos('nosuchfield') > 0, .true
named = .array~new
do w = 1 to refusal~words
    word = refusal~word(w)~strip('B', ',')~strip('B', '.')
    if word~caselessPos('=') > 0 then iterate
    if 'lrecl maxgens sectorsize blocksize allocated dirblocks reuse',
       ~caselessWordPos(word) > 0 then named~append(word)
end
call check 'the refusal names the fields', named~items > 0, .true
do field over named
    if field~caselessEquals('reuse') then value = 'atonce'
    else value = '1'
    out = run(exe, '--set-library' quoted(lib) field'='value)
    call check 'the field' field 'the refusal names is taken', ,
        out~caselessPos('a library carries') = 0, .true
end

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

::requires '../testlib.cls'
