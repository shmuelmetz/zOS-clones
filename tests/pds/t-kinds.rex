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
   (wylbur.py, written by Claude (Opus 5.5) for Shmuel, 9 December 2026):
   the test asks it for blocks and the Ada kind decodes them, so the two
   implementations are held to each other, not to my reading of the format.

   Written with LLM assistance from Claude (Opus 5), 27 December 2026.

   Needs build\pds\pdsutil (make pds). The WYLBUR cases also need Python
   with repos\tools\src\wylbur.py; they are skipped with a message, never
   silently. */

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
    numberOf(lines, 1), '100.000'
call check 'the second as well', numberOf(lines, 2), '200.000'
call check 'the number is taken out of the text', ,
    textOf(lines, 1)~strip, 'FIRST STATEMENT'
call check 'a record too short for the field has no number', ,
    numberOf(lines, 3), '........'
call check 'and keeps its text', textOf(lines, 3)~strip, 'THIRD, UNNUMBERED'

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
call check 'the columns are the caller''s to say', numberOf(lines, 1), '100.000'

/* A WYLBUR stream: numbers out of the text, fractional, and the text
   compressed. Encoded by the tools' own encoder, in both number forms. */
made = makeWylbur(work)
if made == 0 then
    say 'skip: python or repos\tools\src\wylbur.py is not available'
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
        numberOf(lines, 1), '100.000'
    call check 'and its number comes out of the text', ,
        textOf(lines, 1)~strip, 'STATEMENT ONE'
    lines = run(exe, '--lines' quoted(lib) 'REPORT')
    call check 'read as the member itself, the octets are undivided', ,
        lines~pos('C6C9D9'x) > 0, .true      /* "FIR" inside the blocks */
end

call cleanUp work
return 0

/* ------------------------------------------------------------------ */

/* Ask the tools' own encoder for WYLBUR blocks; 0 if it cannot be run. */
makeWylbur: procedure
    use strict arg work
    src = 'C:\Users\Owner\repos\tools\src'
    if \ .File~new(src'\wylbur.py')~exists then return 0
    script = work || .File~separator || 'makewyl.py'
    s = .Stream~new(script)
    s~open('write replace')
    s~lineout('import sys, os')
    s~lineout('sys.path.insert(0, r"'src'")')
    s~lineout('import wylbur')
    s~lineout('out = r"'work'"')
    s~lineout('lines = [(1000, "FIRST LINE".encode("cp037")),')
    s~lineout('         (1500, "   INDENTED, WITH   RUNS".encode("cp037")),')
    s~lineout('         (12345, "TWELVE POINT THREE".encode("cp037")),')
    s~lineout('         (99000, "LAST".encode("cp037"))]')
    s~lineout('for form in ("F", "H"):')
    s~lineout('    blocks = wylbur.encode(lines, 3156, form)')
    s~lineout('    with open(os.path.join(out, "WYL" + form + ".wyl"), "wb") as f:')
    s~lineout('        for b in blocks: f.write(b)')
    s~close
    address system 'py -I "'script'"' with output stem o. error stem e.
    if rc \== 0 then return 0
    if \ .File~new(work || .File~separator || 'WYLF.wyl')~exists then return 0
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

::requires '..\testlib.cls'
