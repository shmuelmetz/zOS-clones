/* t-concatenation.rex -- what a concatenation does, from framework.md 4.1.

   A concatenation is an ordered list of libraries, searched in turn; it is
   not a library itself. This holds it to the rules that say what happens
   when more than one part answers to a name, where a write belongs, and
   what a part that is itself a concatenation does:

     - the first part holding a name wins, as on z/OS;
     - a name in more than one part is SHADOWED, and the copies behind the
       winner are named rather than hidden, since the chain cannot reach
       them at all;
     - a write belongs to the FIRST part, as a DD opened for output writes
       to the first data set of a concatenation, whatever part a member was
       read from;
     - a part may itself be a concatenation ([ and ] in the argument list),
       and resolving a name descends through it;
     - what the chain cannot hold is the union of what its parts cannot,
       named part by part;
     - space is reported per part and never totalled.

   Written with LLM assistance from Claude (Opus 5), 28 December 2026.

   Needs build\pds\pdsutil (make pds) and, for the tar part, tar on PATH.
   A test that needs either says so and is skipped with a message. */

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
work = work || sep || 'zos-clones-concatenation-test'
call cleanUp work
call SysMkDir work

one = work || sep || 'ONE'
two = work || sep || 'TWO'
a = work || sep || 'a.txt'
b = work || sep || 'b.txt'
call writeFile a, 'from the first part' || '0A'x
call writeFile b, 'from the second part' || '0A'x

call run exe, '--create' quoted(one) 'lrecl=80'
call run exe, '--add' quoted(one) 'ALPHA' quoted(a)
call run exe, '--add' quoted(one) 'SHARED' quoted(a)
call run exe, '--create' quoted(two) 'lrecl=80'
call run exe, '--add' quoted(two) 'BETA' quoted(b)
call run exe, '--add' quoted(two) 'SHARED' quoted(b)

/* 1. SEARCH ORDER, AND WHAT IS BEHIND THE WINNER. */
out = run(exe, '--concat' quoted(one) quoted(two))
call check 'a chain reports its parts', field(out, 'parts'), 2
call check 'a name in the first part comes from it', ,
    memberPart(out, 'ALPHA'), 1
call check 'a name in the second part comes from it', ,
    memberPart(out, 'BETA'), 2
call check 'a name in both comes from the first', ,
    memberPart(out, 'SHARED'), 1
call check 'and the copy behind it is named, not hidden', ,
    out~caselessPos('also in part 2') > 0, .true
call check 'with the reason it cannot be reached', ,
    out~caselessPos('the first part holding a name wins') > 0, .true
call check 'a name in one part only is not called shadowed', ,
    countStr(out, 'also in part'), 1

/* The member picked out of the chain is the winner's: --show names the
   path it was read from, which is the first part's file. */
show = run(exe, '--show' quoted(one) 'SHARED')
call check 'the member read is the winning part''s', ,
    field(show, 'path')~caselessPos('ONE') > 0, .true
call check 'and it was read as part one', field(show, 'part'), 1

/* 2. A WRITE GOES TO THE FIRST PART, whatever part a read would find.
   That is the original's rule -- a DD opened for output writes to the first
   data set, an ISPF edit of a member found further down saves to the first
   library -- so the chain owns it (Shmuel, 28 December 2026: "The abstract
   container class supports write"; framework.md 8, rule 0f). */
call check 'the chain names the part a write goes to', ,
    field(out, 'write-to')~word(1) field(out, 'write-to')~word(2), 'part 1'
call check 'and it says what writing there would hide', ,
    field(out, 'write-to')~caselessPos('hides') > 0, .true

/* Writing through the chain: the copy goes into part 1 and the copy in
   part 2 stays where it is, readable in that library and unreachable
   through the chain. The program says that BEFORE it writes. */
new = work || sep || 'n.txt'
call writeFile new, 'written through the chain' || '0A'x
wrote = run(exe, '--concat-add SHARED' quoted(new) quoted(one) quoted(two))
call check 'a write through the chain goes to part 1', ,
    field(wrote, 'write-to')~word(1) field(wrote, 'write-to')~word(2), ,
    'part 1'
call check 'and says what it hides', ,
    field(wrote, 'hides')~caselessPos('part 2') > 0, .true
call check 'the member is replaced in part 1', ,
    field(wrote, 'replaced'), 'SHARED'
call check 'and part 2 still holds its own copy', ,
    run(exe, '--list' quoted(two))~caselessPos('SHARED') > 0, .true

/* A delete takes the name out of the first part only. A name that only a
   later part holds is refused, with the part that has one named: reaching
   into part 3 because part 1 has nothing of that name would be the worst
   kind of helpfulness. */
out2 = run(exe, '--concat-delete BETA' quoted(one) quoted(two))
call check 'a delete of a name part 1 lacks is refused', ,
    out2~caselessPos('has no member named') > 0, .true
call check 'and names the part that does hold one', ,
    out2~caselessPos('part 2') > 0, .true
call check 'and says nothing was deleted', ,
    out2~caselessPos('nothing was deleted') > 0, .true
call check 'so the member is still there', ,
    run(exe, '--list' quoted(two))~caselessPos('BETA') > 0, .true

out = run(exe, '--concat' quoted(one) quoted(two))

/* A chain of one part says nothing about hiding: there is nothing behind
   it, and a warning with no case to warn of is noise. */
single = run(exe, '--concat' quoted(one))
call check 'one part is still a write target', ,
    field(single, 'write-to')~word(1) field(single, 'write-to')~word(2), ,
    'part 1'
call check 'and nothing is said about hiding', ,
    field(single, 'write-to')~caselessPos('hides') = 0, .true

/* 3. A PART THAT IS ITSELF A CONCATENATION. */
nested = run(exe, '--concat' quoted(one) '[' quoted(two) ']')
call check 'a nested part counts as one part', field(nested, 'parts'), 2
call check 'and says what it is', field(nested, 'part 2'), 'concatenation'
call check 'a name inside it resolves through it', ,
    memberPart(nested, 'BETA'), 2
call check 'and the first part still wins over it', ,
    memberPart(nested, 'SHARED'), 1

/* A list that opens a nested part and never closes it is refused, and so
   is a ] with nothing open: both are mistakes in the list itself. */
out = run(exe, '--concat' quoted(one) '[' quoted(two))
call check 'an unclosed nested part is refused', ,
    out~caselessPos('never closed') > 0, .true
out = run(exe, '--concat' quoted(one) ']')
call check 'and a close with nothing open', ,
    out~caselessPos('with no [') > 0, .true

/* 4. SPACE IS PER PART AND NEVER TOTALLED: the parts may sit on different
   file systems, each allocating in units of its own, and a tar allocates
   nothing of its own, so a chain-wide figure would be a number no file
   system would honour. */
call run exe, '--set-library' quoted(one) 'allocated=8'
out = run(exe, '--concat' quoted(one) quoted(two))
call check 'each part reports its own space', ,
    out~caselessPos('part 1 space') > 0, .true
call check 'and the other part its own', ,
    out~caselessPos('part 2 space') > 0, .true
call check 'and there is no total', ,
    out~caselessPos('total') = 0, .true

/* 5. WHAT THE CHAIN CANNOT HOLD IS THE UNION, NAMED PART BY PART. Needs
   tar; skipped with a message if it is not there. */
tarsrc = work || sep || 'tarsrc'
call SysMkDir tarsrc
call writeFile tarsrc || sep || 'GAMMA', 'in the tar' || '0A'x
archive = work || sep || 'three.tar'
/* GNU tar reads "C:/..." as a remote host (host:path), so the archive is
   built from relative names with the current directory moved instead. */
here = directory()
call directory tarsrc
address system 'tar -cf ..' || sep || 'three.tar .' ,
    with output stem tout. error stem terr.
call directory here
if \ .File~new(archive)~exists then
    say 'skip: tar is not on PATH, so the mixed-kind cases are not run'
else do
    out = run(exe, '--concat' quoted(one) quoted(archive))
    call check 'a chain takes parts of different kinds', ,
        field(out, 'part 2'), 'tar'
    call check 'and names what the part cannot hold, part by part', ,
        field(out, 'cannot-hold')~caselessPos('tar:') > 0, .true
    call check 'a member of the tar is reached through the chain', ,
        memberPart(out, 'GAMMA'), 2
    /* The library whose statistics govern a member is the one it was found
       in: the PDS keeps them, the tar keeps none, and the chain has no
       single answer to give. */
    call check 'the PDS part keeps statistics', ,
        run(exe, '--format' quoted(one))~caselessPos('by_extension') > 0, .true
    call check 'and the tar part keeps none', ,
        run(exe, '--format' quoted(archive))~caselessPos('none') > 0, .true

    /* WHETHER A PART CAN TAKE A WRITE IS THE FORMAT'S PROPERTY, and a
       chain whose first part cannot says so rather than failing at the
       write. The refusal says it is this program that cannot write a tar
       yet, not that the format forbids it: a zip allows adding and
       replacing members at the expense of space (Shmuel, 28 December
       2026), and these classes will take writing as they gain it. */
    first = run(exe, '--concat' quoted(archive) quoted(one))
    call check 'a chain led by a tar says it cannot take a write', ,
        field(first, 'write-to')~caselessPos('cannot take a write') > 0, .true
    refused = run(exe, '--concat-add DELTA' quoted(new) ,
        quoted(archive) quoted(one))
    call check 'and a write to it is refused by name', ,
        refused~caselessPos('NOT_WRITABLE') > 0, .true
    call check 'saying it is not implemented rather than impossible', ,
        refused~caselessPos('not implemented here yet') > 0, .true
    call check 'and nothing of the member reached the first part', ,
        run(exe, '--concat' quoted(archive) ,
            quoted(one))~caselessPos('DELTA') = 0, .true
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
        if line~caselessAbbrev(name) then
            return line~substr(name~length + 1)~strip
    end
    return '<no line labelled' name'>'

/* Which part a listed member came from. */
memberPart: procedure
    use strict arg text, member
    rest = text
    do while rest \== ''
        parse var rest line '0A'x rest
        parse var line name 'from part' part
        if name~strip == member then return part~strip~word(1)
    end
    return '<' || member 'is not listed>'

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
