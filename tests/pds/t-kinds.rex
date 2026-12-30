/* t-kinds.rex -- Shmuel's four kinds of source, 27 December 2026:

       source
           concatenation member
           unsequenced stream
           sequenced stream
           wylbur stream

   What the three stream kinds differ in is numbering, so that is what this
   holds them to: an unsequenced stream has no numbers at all; a sequenced
   stream's numbers come out of a fixed column range and out of the text; a
   WYLBUR stream's numbers were never in the text and are fractional.

   The WYLBUR case is checked against the tools repository's own encoder
   (wylbur.cls, written by Claude (Opus 5.5) for Shmuel, 9 December 2026):
   the test asks it for blocks and the Ada kind decodes them, so the two
   implementations are held to each other, not to my reading of the format.

   Written with LLM assistance from Claude (Opus 5), 27 December 2026.

   Needs build\pds\pdsutil (make pds). The WYLBUR cases also need
   repos\tools\src\wylbur.cls, through tests\pds\wylfixture.cls; they are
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
work = work || sep || 'zos-clones-kinds-test'
call cleanUp work
call SysMkDir work

/* An unsequenced stream: records, no numbers anywhere. */
call writeFile work || sep || 'PLAIN.TXT', 'line one' || '0D0A'x ,
    || 'line two' || '0D0A'x || 'line three' || '0D0A'x
out = run(exe, '--show' quoted(work || sep || 'PLAIN.TXT'))
call check 'a plain file is an unsequenced stream', field(out, 'source-kind'), ,
    'unsequenced stream'
call check 'with its records as lines', field(out, 'lines'), '3'
call check 'and no numbers', field(out, 'numbered'), 'no'
call check 'which is what it cannot hold', ,
    out~caselessPos('line numbers') > 0, .true
lines = run(exe, '--lines' quoted(work || sep || 'PLAIN.TXT'))
call check 'an unsequenced line is its text alone', lineOf(lines, 1), 'line one'

/* A sequenced stream: the number is in columns 73 to 80 of the record
   image, and comes OUT of the text. The third record is too short for the
   field, which is not an error: the number is simply not there. */
seq = left('FIRST STATEMENT', 72) || '00000100' || '0D0A'x ,
    || left('SECOND STATEMENT', 72) || '00000200' || '0D0A'x ,
    || 'THIRD, UNNUMBERED' || '0D0A'x
call writeFile work || sep || 'SEQ.TXT', seq
lines = run(exe, '--lines' quoted(work || sep || 'SEQ.TXT') '--seq=73:80')
refused = run(exe, '--lines' quoted(work || sep || 'SEQ.TXT') '--seq')
call check 'asking for a sequenced read with no columns is refused', ,
    refused~caselessPos('no default field') > 0, .true
call check 'a sequence number is read as a whole number', ,
    numberOf(lines, 1), '100'
call check 'the second as well', numberOf(lines, 2), '200'
call check 'the number is taken out of the text', ,
    textOf(lines, 1)~strip, 'FIRST STATEMENT'
/* The dots are the width of the form this scheme uses: six digits of
   whole lines, not WYLBUR's iiii.fff. */
call check 'a record too short for the field has no number', ,
    numberOf(lines, 3), '......'
call check 'and keeps its text', textOf(lines, 3)~strip, 'THIRD, UNNUMBERED'

/* A field whose last two columns are the line's modification level, which a
   statistics-bearing standard field has (SC19-3621-70): --seq=73:78:80 is
   six digits of number and two of level, and the command lists both. The
   package is held to this in pds/tests/t_numbering.adb; what is checked here
   is the OPTION -- that the command takes a third column at all, and shows
   what it read. 00 is a level and must not print as none. */
lvl = left('FIRST LINE', 72) || '00040002' || '0D0A'x ,
    || left('SECOND LINE', 72) || '00050000' || '0D0A'x ,
    || left('THIRD LINE', 72) || '000600  ' || '0D0A'x
call writeFile work || sep || 'LVL.TXT', lvl
lines = run(exe, '--lines' quoted(work || sep || 'LVL.TXT') '--seq=73:78:80')
call check 'the number is the six digits the field gives it', ,
    numberOf(lines, 1), '400'
call check 'and the level is listed beside it', ,
    lineOf(lines, 1)~word(2), '02'
call check 'a level of zero prints as a level', ,
    lineOf(lines, 2)~word(2), '00'
call check 'and a blank level field as none', ,
    lineOf(lines, 3)~word(2), 'none'
call check 'the text comes after both', ,
    lineOf(lines, 1)~word(3) || ' ' || lineOf(lines, 1)~word(4), 'FIRST LINE'

/* The same file with the field named as eight digits of number: the level's
   columns are part of the number then, which is what a member with no
   statistics has, and the listing does not change from what it always was. */
lines = run(exe, '--lines' quoted(work || sep || 'LVL.TXT') '--seq=73:80')
call check 'eight digits of number is still eight digits of number', ,
    numberOf(lines, 1), '40002'
call check 'and no level is listed', lineOf(lines, 1)~word(2), 'FIRST'

/* The same file read as unsequenced keeps the number in the text: which
   columns hold a number is the caller's to say, since nothing in the octets
   can tell. */
lines = run(exe, '--lines' quoted(work || sep || 'SEQ.TXT'))
call check 'read unsequenced, the field is data', ,
    lineOf(lines, 1)~caselessPos('00000100') > 0, .true

/* Columns other than the default, as COBOL's old form has them. */
cob = '000100' || left('IDENTIFICATION DIVISION.', 40) || '0D0A'x
call writeFile work || sep || 'COB.TXT', cob
lines = run(exe, '--lines' quoted(work || sep || 'COB.TXT') '--seq=1:6')
call check 'the columns are the caller''s to say', numberOf(lines, 1), '100'

/* A WYLBUR stream: numbers out of the text, fractional, and the text
   compressed. Encoded by the tools' own encoder, in both number forms. */
made = wylFiles(work, path(repo, 'codepage', 'tables', '037.tbl'))
if made == 0 then
    say 'skip: repos/tools/src/wylbur.cls is not available'
else do form over .array~of('F', 'H')
    path = work || sep || 'WYL' || form || '.wyl'
    lines = run(exe, '--lines' quoted(path) '--wylbur')
    call check 'a WYLBUR stream keeps whole numbers ('form')', ,
        numberOf(lines, 1), '1.000'
    call check 'and fractional ones ('form')', numberOf(lines, 3), '12.345'
    call check 'the last line number ('form')', numberOf(lines, 4), '99.000'
    out = run(exe, '--show' quoted(path))
    call check 'a .wyl file shown plainly is still a stream ('form')', ,
        out~caselessPos('stream') > 0, .true

    /* The text: EBCDIC as stored, which is right -- translating it is the
       code page service's work, not this kind's. X'40' is its blank, so a
       run of blanks restored by the decompression shows as X'40's. */
    text = textOf(lines, 2)
    call check 'blank runs are restored ('form')', ,
        text~pos('404040'x) > 0, .true
    call check 'and the text is EBCDIC, untranslated ('form')', ,
        text~pos('C9D5C4'x) > 0, .true        /* "IND" in code page 037 */
end

/* The four kinds stand side by side, so a member stored in WYLBUR edit
   format or with a sequence field is read as that stream kind over the
   member's octets: the numbering is the stream kind's, the member is where
   the octets came from, and the library's attributes come with it. */
if made \== 0 then do
    lib = work || sep || 'WYLLIB'
    call SysMkDir lib
    call copyFile work || sep || 'WYLF.wyl', lib || sep || 'REPORT'
    call writeFile lib || sep || 'SEQMEM', ,
        left('STATEMENT ONE', 72) || '00000100' || '0D0A'x
    lines = run(exe, '--lines' quoted(lib) 'REPORT --wylbur')
    call check 'a WYLBUR member is read as a wylbur stream', ,
        numberOf(lines, 1), '1.000'
    call check 'with its fractional numbers', numberOf(lines, 3), '12.345'
    /* Either the columns are given, or the member's entry says what it
       carries; nothing is assumed. Here they are given. */
    lines = run(exe, '--lines' quoted(lib) 'SEQMEM --seq=73:80')
    call check 'a sequenced member is read as a sequenced stream', ,
        numberOf(lines, 1), '100'
    call check 'and its number comes out of the text', ,
        textOf(lines, 1)~strip, 'STATEMENT ONE'
    lines = run(exe, '--lines' quoted(lib) 'REPORT')
    call check 'read as the member itself, the octets are undivided', ,
        lines~pos('C6C9D9'x) > 0, .true      /* "FIR" inside the blocks */
end

call cleanUp work
return 0

/* ------------------------------------------------------------------ */

/* Ask the tools' own encoder for WYLBUR blocks in both number forms; 0 if it
   is not on this machine. The blank runs in the second line are there to be
   compressed and restored. */
wylFiles: procedure
    use strict arg work, tablePath
    lines = .array~of(.array~of(1000,  'FIRST LINE'), ,
                      .array~of(1500,  '   INDENTED, WITH   RUNS'), ,
                      .array~of(12345, 'TWELVE POINT THREE'), ,
                      .array~of(99000, 'LAST'))
    do form over .array~of('F', 'H')
        path = work || .File~separator || 'WYL' || form || '.wyl'
        if makeWylbur(path, form, lines, tablePath) == 0 then return 0
    end
    return 1

copyFile: procedure
    use strict arg from, to
    i = .Stream~new(from); i~open('read')
    o = .Stream~new(to); o~open('write replace')
    o~charout(i~charin(1, i~chars))
    i~close; o~close
    return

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

/* The value of one labelled line of --show output. */
field: procedure
    use strict arg text, name
    rest = text
    do while rest \== ''
        parse var rest line '0A'x rest
        if line~caselessAbbrev(name) then
            return line~substr(name~length + 1)~strip
    end
    return '<no line labelled' name'>'

/* The nth line of --lines output, whole. */
lineOf: procedure
    use strict arg text, n
    rest = text
    do i = 1 to n
        parse var rest line '0A'x rest
    end
    return line

/* Its number and its text, as --lines shows them: "number text". */
numberOf: procedure
    use strict arg text, n
    return lineOf(text, n)~word(1)

textOf: procedure
    use strict arg text, n
    line = lineOf(text, n)
    return line~substr(line~wordIndex(2))

cleanUp: procedure
    use strict arg dir
    if .File~new(dir)~exists then do
        call SysFileTree dir || .File~separator || '*', 'found.', 'FOS'
        do i = found.0 to 1 by -1
            call SysFileDelete found.i
        end
        call SysRmDir dir
    end
    return

::requires '../testlib.cls'
::requires 'wylfixture.cls'
