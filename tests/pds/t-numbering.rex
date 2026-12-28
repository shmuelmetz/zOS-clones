/* t-numbering.rex -- ISPF and WYLBUR numbering in the simulated PDS.

   Shmuel, 28 December 2026: "part of the original simulated pds requirements
   was support ispf and wylbur numbering."

   What this holds the package to:

   - the member's entry records which numbering it carries, and an entry file
     written before the field existed still loads;
   - ISPF STD is the LAST eight columns of a fixed-length record and the
     FIRST eight of a variable-length one, so the record format decides
     where the field is;
   - ISPF COB is columns 1 to 6 whatever the record format;
   - a member with both fields can be read by either, the standard one by
     default;
   - WYLBUR numbering is read by the WYLBUR kind, with its fractional
     numbers, and no columns are involved;
   - a member said to carry STD numbering whose record format was never
     recorded is refused with a message that says what is missing -- and can
     still be shown, because a user asking what is wrong must not be refused
     the one thing that would tell them;
   - in every case the number comes OUT of the text.

   Written with LLM assistance from Claude (Opus 5), 28 December 2026.

   Needs build\pds\pdsutil (make pds). The WYLBUR case also needs Python
   with repos\tools\src\wylbur.py; it is skipped with a message. */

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
work = work || sep || 'zos-clones-numbering-test'
call cleanUp work
call SysMkDir work
lib = work || sep || 'LIB'
call SysMkDir lib

/* Fixed-length records, numbers in the last eight columns of 80. */
call writeFile lib || sep || 'FIXED', ,
    left('FIRST STATEMENT', 72) || '00000100' || '0D0A'x ,
    || left('SECOND STATEMENT', 72) || '00000200' || '0D0A'x
/* Variable-length records, numbers in the first eight. */
call writeFile lib || sep || 'VARYING', ,
    '00000100 FIRST OF THE VARIABLE RECORDS' || '0D0A'x ,
    || '00000200 SECOND' || '0D0A'x
/* COBOL numbering, columns 1 to 6. */
call writeFile lib || sep || 'COBPROG', ,
    '000100 IDENTIFICATION DIVISION.' || '0D0A'x ,
    || '000200 PROGRAM-ID. DEMO.' || '0D0A'x
/* Said to be numbered, with no record format to place the field. */
call writeFile lib || sep || 'NOFMT', 'SOMETHING' || '0D0A'x

call run exe, '--set' quoted(lib) 'FIXED recfm=F lrecl=80 numbering=std'
call run exe, '--set' quoted(lib) 'VARYING recfm=V numbering=std'
call run exe, '--set' quoted(lib) 'COBPROG recfm=F lrecl=80 numbering=cob'
call run exe, '--set' quoted(lib) 'NOFMT numbering=std'

/* The entry file records it, in a field of its own. */
entry = charIn(lib || sep || 'PDSDIR', 1, .File~new(lib || sep || 'PDSDIR')~length)
call stream lib || sep || 'PDSDIR', 'c', 'close'
call check 'the entry file names the numbering field', ,
    entry~pos('numbering') > 0, .true
call check 'and records what a member carries', ,
    entry~pos('|std') > 0, .true

/* ISPF STD, fixed-length: the last eight columns. */
show = run(exe, '--show' quoted(lib) 'FIXED')
call check 'a member carrying STD numbering says so', ,
    field(show, 'numbering'), 'std'
call check 'and is read as numbered', field(show, 'numbered'), 'yes'
call check 'the standard field of a fixed-length record is the last eight', ,
    field(show, 'number-field'), 'columns 73 to 80'
lines = run(exe, '--lines' quoted(lib) 'FIXED')
call check 'its numbers are read', numberOf(lines, 1), '100.000'
call check 'the second as well', numberOf(lines, 2), '200.000'
call check 'and the number is out of the text', ,
    textOf(lines, 1)~strip, 'FIRST STATEMENT'

/* ISPF STD, variable-length: the first eight columns. The same NUM STD
   means different columns, which is why the record format is needed. */
show = run(exe, '--show' quoted(lib) 'VARYING')
call check 'the standard field of a variable-length record is the first eight', ,
    field(show, 'number-field'), 'columns 1 to 8'
lines = run(exe, '--lines' quoted(lib) 'VARYING')
call check 'a variable-length member''s numbers are read', ,
    numberOf(lines, 1), '100.000'
call check 'and the leading field is out of the text', ,
    textOf(lines, 1)~strip, 'FIRST OF THE VARIABLE RECORDS'

/* ISPF COB: columns 1 to 6, whatever the record format. */
show = run(exe, '--show' quoted(lib) 'COBPROG')
call check 'the COBOL field is columns 1 to 6', ,
    field(show, 'number-field'), 'columns 1 to 6'
lines = run(exe, '--lines' quoted(lib) 'COBPROG')
call check 'a COBOL-numbered member''s numbers are read', ,
    numberOf(lines, 1), '100.000'
call check 'and that field is out of the text', ,
    textOf(lines, 1)~strip, 'IDENTIFICATION DIVISION.'

/* Both fields: ISPF keeps the standard field and the COBOL field together,
   so a member may carry both. The standard one is taken by default and the
   COBOL one on asking. */
call writeFile lib || sep || 'BOTH', ,
    '000100' || left(' MOVE A TO B.', 66) || '00000100' || '0D0A'x ,
    || '000200' || left(' MOVE B TO C.', 66) || '00000200' || '0D0A'x
call run exe, '--set' quoted(lib) 'BOTH recfm=F lrecl=80 numbering=stdcob'
show = run(exe, '--show' quoted(lib) 'BOTH')
call check 'a member may carry both ISPF fields', ,
    field(show, 'numbering'), 'stdcob'
call check 'where the standard field is the one taken by default', ,
    field(show, 'number-field'), 'columns 73 to 80'
lines = run(exe, '--lines' quoted(lib) 'BOTH')
call check 'read by default, the standard field gives the number', ,
    numberOf(lines, 1), '100.000'
call check 'and the COBOL field is still in the text, as ISPF keeps it', ,
    textOf(lines, 1)~strip~left(6), '000100'
lines = run(exe, '--lines' quoted(lib) 'BOTH --cob-field')
call check 'the COBOL field can be asked for instead', ,
    numberOf(lines, 1), '100.000'
call check 'and then it is out of the text', ,
    textOf(lines, 1)~strip~left(4), 'MOVE'

/* Reading a field where the text is, rather than a number, is refused: a
   wrong column range read silently as data would be worse. */
out = run(exe, '--lines' quoted(lib) 'FIXED --seq=1:6')
call check 'text read as a sequence field is refused', ,
    out~caselessPos('not a sequence number') > 0, .true

/* Numbered, but nothing says where the field is: refused, and the message
   says what is missing, not what the rule is. */
out = run(exe, '--lines' quoted(lib) 'NOFMT')
call check 'STD numbering without a record format is refused', ,
    out~caselessPos('record format') > 0, .true
show = run(exe, '--show' quoted(lib) 'NOFMT')
call check 'but the member can still be shown', ,
    show~caselessPos('member') > 0, .true
call check 'with the trouble named', ,
    show~caselessPos('not known') > 0 | show~caselessPos('cannot read') > 0, ,
    .true

/* An entry file written before the numbering field existed still loads: a
   member with no field reads as unnumbered. */
old = lib || sep || 'PDSDIR'
call writeFile old, 'PDSDIR 1' || '0D0A'x ,
    || 'FIXED|.|.|.|.|.|.|.|.|F|80|.|.' || '0D0A'x
show = run(exe, '--show' quoted(lib) 'FIXED')
call check 'an entry file without the field still loads', ,
    field(show, 'numbering'), 'none'

/* WYLBUR numbering: fractional, and no columns at all. */
if makeWylbur(work) == 0 then
    say 'skip: python or repos\tools\src\wylbur.py is not available'
else do
    call copyFile work || sep || 'WYLF.wyl', lib || sep || 'REPORT'
    call run exe, '--set' quoted(lib) 'REPORT numbering=wylbur'
    show = run(exe, '--show' quoted(lib) 'REPORT')
    call check 'a WYLBUR-numbered member says so', ,
        field(show, 'numbering'), 'wylbur'
    call check 'and has no field in the record', ,
        show~caselessPos('number-field') = 0, .true
    call check 'it is read as a wylbur stream', ,
        field(show, 'source-kind'), 'wylbur stream'
    lines = run(exe, '--lines' quoted(lib) 'REPORT')
    call check 'with whole numbers', numberOf(lines, 1), '1.000'
    call check 'and fractional ones', numberOf(lines, 3), '12.345'
end

call cleanUp work
return 0

/* ------------------------------------------------------------------ */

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
    s~lineout('         (1500, "   INDENTED".encode("cp037")),')
    s~lineout('         (12345, "TWELVE POINT THREE".encode("cp037")),')
    s~lineout('         (99000, "LAST".encode("cp037"))]')
    s~lineout('blocks = wylbur.encode(lines, 3156, "F")')
    s~lineout('with open(os.path.join(out, "WYLF.wyl"), "wb") as f:')
    s~lineout('    for b in blocks: f.write(b)')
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

field: procedure
    use strict arg text, name
    rest = text
    do while rest \== ''
        parse var rest line '0A'x rest
        if line~caselessAbbrev(name) then
            return line~substr(name~length + 1)~strip
    end
    return '<no line labelled' name'>'

lineOf: procedure
    use strict arg text, n
    rest = text
    do i = 1 to n
        parse var rest line '0A'x rest
    end
    return line

numberOf: procedure
    use strict arg text, n
    return lineOf(text, n)~word(1)

textOf: procedure
    use strict arg text, n
    line = lineOf(text, n)
    if line~words() < 2 then return ''
    return line~substr(line~wordIndex(2))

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
