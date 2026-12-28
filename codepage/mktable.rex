#!/usr/bin/env rexx
/* mktable.rex -- make a .tbl table from an ICU .ucm charset file.
   Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
   (Shmuel), 27 December 2026. License: MIT, with the repository.

   Usage:  rexx codepage\mktable.rex <ucm file> <page name> <output .tbl>

   A .ucm maps Unicode to bytes; a .tbl maps bytes to Unicode, which is what
   Code_Pages loads, so this inverts the file. Only round-trip mappings
   (flag |0) are taken: a fallback (|1) maps a second character onto a byte
   already used, which is a substitution, and this service substitutes
   nothing.

   Every byte the file does not mention is written as undefined, not left
   out: Code_Pages rejects a table with a byte missing, so the gap must be
   explicit. A byte claimed twice is an error naming both code points. */

parse arg ucmFile pageName outFile
if ucmFile = '' | pageName = '' | outFile = '' then do
    say 'usage: rexx mktable.rex <ucm file> <page name> <output .tbl>'
    return 2
end

src = .Stream~new(ucmFile)
if src~query('exists') == '' then do
    say 'mktable: no such file:' ucmFile
    return 2
end

point = .directory~new          /* byte (hex) -> code point (hex) */
claim = .directory~new          /* byte (hex) -> the code point that claimed it */
lineNo = 0
taken = 0
inMap = 0
do while src~lines > 0
    line = src~linein
    lineNo = lineNo + 1
    stripped = strip(line)
    if stripped == 'CHARMAP' then do
        inMap = 1
        iterate
    end
    if stripped == 'END CHARMAP' then leave
    if inMap = 0 then iterate
    if stripped == '' | left(stripped, 1) == '#' then iterate

    parse var stripped '<U' uniHex '>' rest
    parse var rest '\x' byteHex ' ' flag
    uniHex = strip(uniHex); byteHex = strip(byteHex); flag = strip(flag)
    if uniHex == '' | byteHex == '' then do
        say 'mktable:' ucmFile 'line' lineNo': cannot read "'stripped'"'
        return 1
    end
    if flag \== '|0' then iterate          /* fallback: not a mapping of ours */
    byteHex = right(translate(byteHex), 2, '0')
    if claim~hasIndex(byteHex) then do
        say 'mktable:' ucmFile 'line' lineNo': byte' byteHex 'is claimed by',
            'both U+'claim[byteHex] 'and U+'uniHex
        return 1
    end
    claim[byteHex] = uniHex
    point[byteHex] = right(translate(uniHex), 4, '0')
    taken = taken + 1
end
src~close

out = .Stream~new(outFile)
out~open('write replace')
out~lineout('# Code page' pageName '-- from' filespec('Name', ucmFile))
out~lineout('# One line per byte: byte in hex, then the Unicode code point in')
out~lineout('# hex, or "undefined". An undefined byte is never altered: it is')
out~lineout('# carried through unchanged, as framework.md section 2 requires of')
out~lineout('# a file written back byte for byte.')
out~lineout('# Made by codepage\mktable.rex from the round-trip mappings of the')
out~lineout('# ICU charset file named above; its provenance is in that file.')
undef = 0
do b = 0 to 255
    key = right(d2x(b), 2, '0')
    if point~hasIndex(key) then
        out~lineout(key point[key])
    else do
        out~lineout(key 'undefined')
        undef = undef + 1
    end
end
out~close
say pageName':' taken 'mappings,' undef 'bytes undefined ->' outFile
return 0
