#!/usr/bin/env rexx
/* t-metrics.rex -- how wide a run of text is, and how far a font reaches
   above and below the line: dcf/design.md section 4.2, and the cell rule of
   dcf/device-description.md section 2.

   The flaw this fixes was in the design, not only in the code: nothing could
   be asked how wide anything was, so the only renderer the model could carry
   was a monopitch one. The assertions below are therefore as much about what
   is refused -- a proportional font's advances, a cell's width in a font that
   has no cells -- as about what is answered. A width invented where none is
   known is a line laid out wrongly and no diagnostic anywhere.

   Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026. */

parse source . . myself
suite = .File~new(myself)~parentFile~absolutePath
root  = .File~new(suite)~parentFile~parentFile~absolutePath
sep   = .File~separator
exe   = root || sep || 'build' || sep || 'dcf' || sep || 'fontcheck'
if sep == '\' then exe = exe || '.exe'
shipped = root || sep || 'dcf' || sep || 'fonts'

if \ .File~new(exe)~exists then do
    say 'skip: fontcheck is not built (make dcf)'
    exit 0
end

work = value('TEMP',, 'ENVIRONMENT') || sep || 'zos-clones-metrics-test'
call SysMkDir work

/* The cell rule, which needs no font: a combining mark takes none, an East
   Asian W or F takes two, every other character one. This is why counting
   characters is not counting width even on a terminal -- a pointed Hebrew
   word would break the line early by the number of points. */
/* The text goes in as hex octets, not as characters: a command line on
   Windows is converted to the console code page between the shell and the
   program, so UTF-8 passed as an argument does not arrive as UTF-8. The
   octets are written out here, which also says plainly what each case is. */
call check 'plain text is one cell a character', count(exe, '616263'), 3
    /* shin, qamats, shin dot, lamed, vav, holam, final mem */
call check 'a pointed Hebrew word is as wide as its letters',,
    count(exe, 'd7a9d6b8d7c1d79cd795d6b9d79d'), 4
    /* U+6F22 U+5B57, both East Asian W */
call check 'an ideograph takes two cells', count(exe, 'e6bca2e5ad97'), 4
call check 'a combining mark alone is nothing', count(exe, 'cc81'), 0

/* What the shipped metrics say. Fractions of the size, so one file serves
   every size: Courier at 10 points advances 6. */
shownAll = run(exe, '"'shipped'"')
call check 'Courier is fixed pitch', pos('Courier fixed', shownAll) > 0, 1
call check 'Helvetica is proportional', pos('Helvetica proportional', shownAll) > 0, 1
call check 'ascent is answered -- it is what &$MAXA names',,
    pos('ascent at 10p  6.290', shownAll) > 0, 1
call check 'descent too -- &$MAXD', pos('descent at 10p  1.570', shownAll) > 0, 1
call check 'a fixed-pitch font says what one cell is wide',,
    pos('one cell at 10p  6.000', shownAll) > 0, 1
call check 'and a proportional one does not', pos('one cell', shownAll~substr(pos('Helvetica', shownAll))), 0
call check 'each font says what file it was read from',,
    pos('Courier.fontmetrics', shownAll) > 0, 1

/* The advance of a run: cells times one advance times the size, for a font
   where that is the truth. */
call check 'five characters of 10-point Courier are 30 points',,
    pos('advance 30.000 POINT', run(exe, '--advance "'shipped'" Courier 10 hello')) > 0, 1
call check 'and at 12 points they are 36',,
    pos('advance 36.000 POINT', run(exe, '--advance "'shipped'" Courier 12 hello')) > 0, 1
call check 'an ideograph is two cells wide in a fixed-pitch font',,
    pos('advance 12.000 POINT',,
        run(exe, '--advance-utf8 "'shipped'" Courier 10 e6bca2')) > 0, 1

/* Refused rather than guessed. A proportional font's advances are per glyph
   and what file they come from is open (design.md section 5, item 3), so
   asking for one is an error that names the open question -- not a number
   taken from some other font. */
proportional = run(exe, '--advance "'shipped'" Helvetica 10 hello')
call check 'a proportional font''s advance is refused',,
    pos('are not read yet', proportional) > 0, 1
call check 'and the refusal names the open question',,
    pos('section 5, item 3', proportional) > 0, 1

/* A font the chain has no metrics for is not a font this program can set.
   The refusal names the font and the chain searched, because "font not
   found" sends a user looking and this does not. */
absent = run(exe, '"'shipped'" Garamond')
call check 'a font with no metrics is refused',,
    pos('has no metrics in the fonts library chain', absent) > 0, 1
call check 'the refusal names the chain searched', pos('dcf', absent) > 0, 1

/* A field that is not a field of a font's metrics is refused, naming the
   file: the same rule a device description follows. */
call writeLines work || sep || 'Odd.fontmetrics', 'pitch = fixed', 'advance = 0.5',,
    'colour = blue'
call check 'an unknown field is refused',,
    pos('is not a field of a font', run(exe, '"'work'"')) > 0, 1

call cleanUp work
exit 0

/* ------------------------------------------------------------------ */

/* The cell count, as a number: the driver prints it with a leading blank and
   a line end, which neither strip nor a comparison with a number survives. */
count: procedure
    use strict arg program, hex
    text = run(program, '--cells-utf8' hex)
    return text~strip~strip('T', '0a'x)~strip + 0

check: procedure expose failed
    use strict arg what, got, want
    if got == want then do
        say 'ok' what
        return
    end
    say 'FAIL' what '-- got' got', wanted' want
    failed = 1
    return

run: procedure
    use strict arg program, arguments = ''
    out = SysTempFileName(value('TEMP',, 'ENVIRONMENT') || .File~separator || 'fnt?????.out')
    address system '"'program'"' arguments '>"'out'" 2>&1'
    text = ''
    stream = .stream~new(out)
    stream~open('read')
    do line over stream~arrayIn
        text = text || line || '0a'x
    end
    stream~close
    call SysFileDelete out
    return text

writeLines: procedure
    file = arg(1)
    stream = .stream~new(file)
    stream~open('write replace')
    do i = 2 to arg()
        stream~lineOut(arg(i))
    end
    stream~close
    return

cleanUp: procedure
    use strict arg dir
    if \ .File~new(dir)~exists then return
    call SysFileTree dir || .File~separator || '*', 'junk.', 'FOS'
    do i = 1 to junk.0
        call SysFileDelete junk.i
    end
    call SysRmDir dir
    return
