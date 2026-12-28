/* t-records.rex -- the shared record I/O service: a member's octets read as
   records, and records written back, through the code page service.

   framework.md section 4.1 lists record I/O (RECFM, LRECL, line ends) as a
   shared package for all three projects. What it must not do is as important
   as what it does: it guesses no format and no length, converts nothing
   without a code page, substitutes nothing for an octet a page leaves
   undefined, and pads with a space taken from the page rather than with a
   constant.

   Written with LLM assistance from Claude (Opus 5), 28 December 2026.

   Needs build\recordio\recio (make recordio). */

repo = path('..', '..')
exe = path(repo, 'build', 'recordio', 'recio.exe')
if \ .File~new(exe)~exists then do
    exe = path(repo, 'build', 'recordio', 'recio')
    if \ .File~new(exe)~exists then do
        say 'skip: build/recordio/recio is not built; run make recordio'
        return 0
    end
end

sep = .File~separator
work = value('TEMP',,'ENVIRONMENT')
if work == '' then work = '.'
work = work || sep || 'zos-clones-recordio-test'
call cleanUp work
call SysMkDir work

text = work || sep || 'text.txt'
call writeFile text, 'FIRST RECORD' || '0A'x || 'SECOND RECORD' || '0A'x

/* Fixed records: written to the record length, padded with the page's own
   space, and read back as whole records. */
fb = work || sep || 'fb80'
out = run(exe, '--build' quoted(fb) '--recfm FB --lrecl 80' ,
    '--codepage 1047 --from' quoted(text))
call check 'records are written', out~caselessPos('wrote 2 records') > 0, .true
call check 'a fixed member is its records, end to end', ,
    .File~new(fb)~length, 160

out = run(exe, '--records' quoted(fb) '--recfm FB --lrecl 80 --codepage 1047')
call check 'and reads back as the same count', field(out, 'records'), '2'
call check 'the first record keeps its text', ,
    recordText(out, 1)~strip, 'FIRST RECORD'
call check 'and is the full record length', recordLength(out, 1), '80'
call check 'the second likewise', recordText(out, 2)~strip, 'SECOND RECORD'

/* The octets are EBCDIC, because that is the code page it was written in:
   the text is converted on the way in, not copied as characters. */
out = run(exe, '--records' quoted(fb) '--recfm FB --lrecl 80')
call check 'without a code page the octets are shown as octets', ,
    recordText(out, 1)~left(10), 'C6C9D9E2E3'    /* FIRST in EBCDIC */
call check 'and the padding is the page space, X''40''', ,
    recordText(out, 1)~right(8), '40404040'

/* Variable records: each carries a four-octet descriptor, which describes
   the record and is not part of it. */
vb = work || sep || 'vb255'
call run exe, '--build' quoted(vb) '--recfm VB --lrecl 255' ,
    '--codepage 1047 --from' quoted(text)
out = run(exe, '--records' quoted(vb) '--recfm VB --lrecl 255 --codepage 1047')
call check 'variable records read back', field(out, 'records'), '2'
call check 'a variable record is as long as its text', ,
    recordLength(out, 1), '12'
call check 'the next one its own length', recordLength(out, 2), '13'
call check 'and the text has no descriptor in it', ,
    recordText(out, 1), 'FIRST RECORD'
call check 'the member carries the descriptors', ,
    .File~new(vb)~length, 12 + 13 + 8      /* two records and two descriptors */

/* Undefined: no record structure at all, so the member is one record. */
out = run(exe, '--records' quoted(fb) '--recfm U --codepage 1047')
call check 'an undefined member is one record', field(out, 'records'), '1'
call check 'and that record is the whole member', recordLength(out, 1), '160'

/* Nothing is guessed. A format that needs a length and has none is refused,
   naming what is missing. */
out = run(exe, '--records' quoted(fb) '--recfm FB --codepage 1047')
call check 'a fixed read with no record length is refused', ,
    out~caselessPos('no record length is recorded') > 0, .true
out = run(exe, '--records' quoted(fb) '--codepage 1047')
call check 'and a read with no record format at all is refused', ,
    out~caselessPos('recorded, not') > 0, .true

/* Octets that do not divide into whole records are an error that says how
   many are over: a reader that dropped them would lose data silently. */
out = run(exe, '--records' quoted(fb) '--recfm FB --lrecl 79 --codepage 1047')
call check 'a member that does not divide into records is refused', ,
    out~caselessPos('2 whole records and 2 octets over') > 0, .true

/* And the message counts: one record is a record, not "1 records". */
out = run(exe, '--records' quoted(fb) '--recfm FB --lrecl 159 --codepage 1047')
call check 'the refusal agrees in number', ,
    out~caselessPos('1 whole record and 1 octet over') > 0, .true

/* A record longer than the record length is refused on the way out, not
   truncated to fit. */
long = work || sep || 'long.txt'
call writeFile long, copies('X', 30) || '0A'x
out = run(exe, '--build' quoted(work || sep || 'short') '--recfm FB --lrecl 20' ,
    '--codepage 1047 --from' quoted(long))
call check 'a record too long for the record length is refused', ,
    out~caselessPos('not truncated to fit') > 0, .true

/* An octet the page leaves undefined is reported with its position and its
   value, and nothing is substituted for it. ISO 8859-8 leaves X'A1'
   undefined, so that is the octet to try. */
odd = work || sep || 'odd'
call writeFile odd, '41'x || 'A1'x || '42'x
out = run(exe, '--records' quoted(odd) '--recfm U --codepage 8859-8')
call check 'an undefined octet is refused, not replaced', ,
    out~caselessPos('leaves undefined') > 0, .true
call check 'and the message names the octet', out~pos("X'A1'") > 0, .true
call check 'and where in the record it is', out~caselessPos('octet 2') > 0, .true
call check 'nothing is substituted for it', ,
    out~pos('?') = 0 & out~caselessPos('FFFD') = 0, .true

/* A character the page cannot hold is refused on the way out, rather than
   transliterated or dropped. */
hebrew = work || sep || 'hebrew.txt'
call writeFile hebrew, 'ALEF ' || 'D790'x || '0A'x      /* U+05D0 in UTF-8 */
out = run(exe, '--build' quoted(work || sep || 'heb') '--recfm FB --lrecl 20' ,
    '--codepage 1047 --from' quoted(hebrew))
call check 'a character the page cannot hold is refused', ,
    out~caselessPos('represent') > 0, .true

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

/* A record line is "<n> <length> <text>". */
recordLine: procedure
    use strict arg text, index
    rest = text
    do while rest \== ''
        parse var rest line '0A'x rest
        parse var line n length rest2
        if n~datatype('W'), n = index then return line
    end
    return ''

recordLength: procedure
    use strict arg text, index
    return recordLine(text, index)~word(2)

recordText: procedure
    use strict arg text, index
    line = recordLine(text, index)
    parse var line n length +0 .
    return line~substr(line~wordIndex(3))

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
