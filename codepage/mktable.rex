#!/usr/bin/env rexx
/* mktable.rex -- make a .tbl table from an ICU .ucm charset file.
   Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
   (Shmuel), 27 December 2026. License: MIT, with the repository.

   Usage:  rexx codepage\mktable.rex <source file> <page name> <output .tbl>

   Two source formats, each the authority for different pages (see
   codepage\README.md):

   * an ICU .ucm charset file, which maps Unicode to octets. A .tbl maps
     octets to Unicode, which is what Code_Pages loads, so this inverts the
     file. Only round-trip mappings (flag |0) are taken: a fallback (|1) maps
     a second character onto a octet already used, which is a substitution,
     and this service substitutes nothing.
   * a Unicode Consortium mapping file (.txt), which maps octets to code
     points already -- "0x41<tab>0x0041<tab>#LATIN CAPITAL LETTER A" -- and
     marks a position the vendor leaves undefined with no code point and
     "#UNDEFINED". Those stay undefined here: an undefined octet with a
     character put on it is the substitution this service exists to avoid.

   The format is told by the file: a .ucm has a CHARMAP line, a Consortium
   file has lines beginning "0x". Neither is guessed from the extension.

   Every octet the file does not mention is written as undefined, not left
   out: Code_Pages rejects a table with a octet missing, so the gap must be
   explicit. A octet claimed twice is an error naming both code points. */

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

/* Which format, by what is in the file rather than by its name. */
probe = .Stream~new(ucmFile)
probe~open('read')
format = 'consortium'
do while probe~lines > 0
    probeLine = strip(probe~linein)
    if probeLine == 'CHARMAP' then do
        format = 'ucm'
        leave
    end
end
probe~close

point = .directory~new          /* octet (hex) -> code point (hex) */
claim = .directory~new          /* octet (hex) -> the code point that claimed it */
lineNo = 0
taken = 0
inMap = 0
do while src~lines > 0
    line = src~linein
    lineNo = lineNo + 1
    stripped = strip(line)

    if format == 'consortium' then do
        /* "0x41<tab>0x0041<tab>#LATIN CAPITAL LETTER A", and a position the
           vendor leaves undefined carries no code point.

           A Microsoft best-fit file has the same line shape, with two
           differences this honours. Its WCTABLE section maps the other way,
           Unicode to octet, so reading past it would fill the table with
           nonsense: the walk stops there. And it gives a round-trip code
           point even for a position it calls undefined, annotating the line
           "Undefined -> Control" or "Undefined -> EUDC"; those are fallbacks
           for round-tripping, the vendor's own word for the position is
           undefined, and that is what the table says. */
        if stripped~caselessPos('WCTABLE') == 1 then leave
        if stripped == '' | left(stripped, 1) == '#' then iterate
        if stripped~caselessPos(';Undefined') > 0 then iterate
        if stripped~left(2)~caselessEquals('0x') = .false then iterate
        parse var stripped '0x' octetHex rest
        octetHex = right(translate(strip(octetHex)), 2, '0')
        parse var rest '0x' uniHex ignored
        uniHex = strip(translate(strip(uniHex)), 'T', '09'x)
        if uniHex == '' then iterate      /* undefined: left out, so undefined */
        if claim~hasIndex(octetHex) then do
            say 'mktable:' ucmFile 'line' lineNo': octet' octetHex 'is claimed',
                'by both U+'claim[octetHex] 'and U+'uniHex
            return 1
        end
        claim[octetHex] = uniHex
        point[octetHex] = right(uniHex, 4, '0')
        taken = taken + 1
        iterate
    end

    if stripped == 'CHARMAP' then do
        inMap = 1
        iterate
    end
    if stripped == 'END CHARMAP' then leave
    if inMap = 0 then iterate
    if stripped == '' | left(stripped, 1) == '#' then iterate

    parse var stripped '<U' uniHex '>' rest
    parse var rest '\x' octetHex ' ' flag
    uniHex = strip(uniHex); octetHex = strip(octetHex); flag = strip(flag)
    if uniHex == '' | octetHex == '' then do
        say 'mktable:' ucmFile 'line' lineNo': cannot read "'stripped'"'
        return 1
    end
    if flag \== '|0' then iterate          /* fallback: not a mapping of ours */
    octetHex = right(translate(octetHex), 2, '0')
    if claim~hasIndex(octetHex) then do
        say 'mktable:' ucmFile 'line' lineNo': octet' octetHex 'is claimed by',
            'both U+'claim[octetHex] 'and U+'uniHex
        return 1
    end
    claim[octetHex] = uniHex
    point[octetHex] = right(translate(uniHex), 4, '0')
    taken = taken + 1
end
src~close

out = .Stream~new(outFile)
out~open('write replace')
/* The architectural level of the table format itself, first line and not a
   comment: his rule of 28 December 2026, "in all visible major data
   structures, include an architectural level", and "part of the structure
   itself, so it's not limited to specific file systems". A reader that meets
   a level it does not know says so instead of guessing at the lines. */
out~lineout('zosclones-codepage-table 1')
out~lineout('# Code page' pageName '-- from' filespec('Name', ucmFile))
out~lineout('# One line per octet: octet in hex, then the Unicode code point in')
out~lineout('# hex, or "undefined". An undefined octet is never altered: it is')
out~lineout('# carried through unchanged, as framework.md section 2 requires of')
out~lineout('# a file written back octet for octet.')
if format == 'ucm' then do
    out~lineout('# Made by codepage\mktable.rex from the round-trip mappings')
    out~lineout('# of the ICU charset file named above; its provenance is in')
    out~lineout('# codepage\ucm\PROVENANCE.md.')
end
else do
    out~lineout('# Made by codepage\mktable.rex from the Unicode Consortium')
    out~lineout('# mapping file named above, which is the vendor''s own table;')
    out~lineout('# its provenance is in codepage\ucm\PROVENANCE.md.')
end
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
say pageName':' taken 'mappings,' undef 'octets undefined ->' outFile
return 0
