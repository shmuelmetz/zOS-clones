#!/usr/bin/env rexx
/* t-devices.rex -- the device descriptions we ship, and the refusals of
   dcf/device-description.md section 4.

   The shipped descriptions are checked as they stand, so that a file edited
   without its specification is a failing test and not a surprise in a
   formatter. The refusals are checked against descriptions written here, each
   wrong in one way, because a refusal nobody has seen fire is a comment.

   Two of these cases are mistakes that were actually made and corrected on
   29 December 2026: a 1403 given a newline character, and a 1403 that
   inherited a bs from its base. A third is what the first correction got
   wrong in its turn -- a line feed beside a carriage control byte, which is
   an ordinary ANSI print file and was briefly refused.

   Needs build/dcf/devcheck (make dcf); skipped with a message, never
   silently, where it is not built.

   Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
   (Shmuel), 29 December 2026. License: MIT, with the repository. */

repo = path('..', '..')
exe = path(repo, 'build', 'dcf', 'devcheck.exe')
if \ .File~new(exe)~exists then do
    exe = path(repo, 'build', 'dcf', 'devcheck')
    if \ .File~new(exe)~exists then do
        say 'skip: build/dcf/devcheck is not built; run make dcf'
        return 0
    end
end

sep = .File~separator
shipped = path(repo, 'dcf', 'devices')

/* What we ship, as it stands. The whole directory in one run, so that a
   description added without a check is caught too. */
all = run(exe, '"'shipped'"')
call check 'every shipped description passes', refused(all), 0
call check 'the shipped 1403 passes',     okLine(all, '1403'), 1
call check 'the shipped text passes',     okLine(all, 'text'), 1
call check 'the shipped terminal passes', okLine(all, 'terminal'), 1
call check 'base-line passes as a base',  pos('a base:', all) > 0, 1

/* The default device follows the platform the program was built for, and is
   a choice between descriptions rather than a field inside one (Shmuel,
   29 December 2026: "make default platform dependent"). The test knows which
   platform this is by the same thing the harness does, and holds the
   program to the description that platform's body names. */
dflt = run(exe, '--default')
if .File~separator == '\' then wanted = 'text-crlf'
else wanted = 'text'
call check 'the default device is the platform''s', word(dflt, 1), wanted
call check 'the default is a description we ship', okLine(all, wanted), 1

/* What a field inherited remembers: the 1403 takes left from its base, and
   says so, which is what --show-device is for. */
show = run(exe, '--show "'shipped'" 1403')
call check 'an inherited field names its file', hasLine(show, 'left', 'base-line.dev'), 1
call check 'a stated field names its own file', hasLine(show, 'line-length', '1403.dev'), 1
call check 'the chain is the device then its base', pos('1403 -> base-line', show) > 0, 1

/* A complete line device, to vary one field at a time. */
work = value('TEMP',,'ENVIRONMENT')
if work == '' then work = '.'
work = work || sep || 'zos-clones-devices-test'
call cleanUp work
call SysMkDir work

good = 'class = line;lines-inch = 6;page-width = 8.5i;page-length = 11i;' ,
    || 'line-length = 80c;bind = 0i;top = 0i;bottom = 0i;left = 0i;' ,
    || 'right = 0i;direction = ltr;reorder = no;code-page = 8859-1;' ,
    || 'nl = lf;carriage-control = none;bs = destructive'

call writeDev work, 'good', good
call check 'a complete line device passes', refused(run(exe, '"'work'" good')), 0

/* Overprinting is done one way. A control byte and a backspace together is
   the description saying it twice and differently, and is refused; either
   alone is a device. A line feed beside a control byte is not a conflict at
   all: an ANSI print file on a byte-stream system is exactly that (Shmuel,
   29 December 2026: "an output stream to a printer is still going to a
   file"). */
call writeDev work, 'both', changed(good, 'carriage-control = none', 'carriage-control = ansi')
call check 'bs beside a carriage control is refused', saysAbout(exe, work, 'both', 'two ways to overprint'), 1

call writeDev work, 'asa', changed(changed(good, 'carriage-control = none', 'carriage-control = ansi'), ';bs = destructive', '')
call check 'a line feed with a control byte passes', refused(run(exe, '"'work'" asa')), 0

recs = changed(good, 'carriage-control = none', 'carriage-control = machine')
recs = changed(recs, ';bs = destructive', '')
call writeDev work, 'recs', changed(recs, 'nl = lf', 'nl = record')
call check 'records with a control byte pass', refused(run(exe, '"'work'" recs')), 0

call writeDev work, 'neither', changed(good, ';bs = destructive', '')
call check 'a line device that says neither is refused', saysAbout(exe, work, 'neither', 'bs is required'), 1

call writeDev work, 'ebcdic', changed(good, 'nl = lf', 'nl = nl')
call check 'nl = nl with an ASCII page is refused', saysAbout(exe, work, 'ebcdic', 'not EBCDIC'), 1

call writeDev work, 'ebcok', changed(changed(good, 'nl = lf', 'nl = nl'), 'code-page = 8859-1', 'code-page = 037')
call check 'nl = nl with 037 passes', refused(run(exe, '"'work'" ebcok')), 0

call writeDev work, 'bare', changed(good, 'page-width = 8.5i', 'page-width = 8.5')
call check 'a measurement without a unit is refused', saysAbout(exe, work, 'bare', 'carries no unit'), 1

call writeDev work, 'cells', 'class = page;lines-inch = 6;page-width = 80c;' ,
    || 'page-length = 11i;bind = 0i;top = 1i;bottom = 1i;left = 1i;right = 1i;' ,
    || 'columns = 1;rotation = 0;direction = ltr;fonts = Courier;reorder = yes'
call check 'cells on a page device are refused', saysAbout(exe, work, 'cells', 'character cells'), 1

/* code-page is of a line device and of a renderer that paginates for itself,
   not of a page device: a PDF renderer writes glyphs encoded by their font,
   so there is no page its text is written in (decided 29 December 2026). */
call writeDev work, 'pagecp', 'class = page;lines-inch = 6;page-width = 8.5i;' ,
    || 'page-length = 11i;bind = 0i;top = 1i;bottom = 1i;left = 1i;right = 1i;' ,
    || 'columns = 1;rotation = 0;direction = ltr;fonts = Courier;reorder = yes;' ,
    || 'code-page = 8859-1'
call check 'code-page on a page device is refused', saysAbout(exe, work, 'pagecp', 'not a field of a page device'), 1

call writeDev work, 'emptyfont', 'class = page;lines-inch = 6;page-width = 8.5i;' ,
    || 'page-length = 11i;bind = 0i;top = 1i;bottom = 1i;left = 1i;right = 1i;' ,
    || 'columns = 1;rotation = 0;direction = ltr;fonts = Courier, , Helvetica;' ,
    || 'reorder = yes'
call check 'an empty name in a list is refused', saysAbout(exe, work, 'emptyfont', 'empty name'), 1

/* The chain: a site's own description in front of the shipped one, which is
   what a chain is for. The option is repeated, one library each, in the
   order searched (device-description.md section 3), the first part holding a
   name wins, and a name held by a later part is shadowed and said to be --
   never refused, and never silent. */
site = work || sep || 'site'
call SysMkDir site
call writeDev site, '1403', 'class = line;like = base-line;lines-inch = 8;' ,
    || 'page-width = 13.2i;page-length = 11i;line-length = 132c;bind = 0i;' ,
    || 'top = 0i;bottom = 0i;left = 0i;right = 0i;direction = ltr;' ,
    || 'reorder = no;code-page = 037;nl = lf;carriage-control = ansi'
chain = run(exe, '--path "'site'" --path "'shipped'" 1403')
call check 'a chain takes the first part holding the name', pos('lines-inch', chain), 0
call check 'the shadowed part is named', pos('shadowed:', chain) > 0, 1
call check 'a shadowed description is not refused', refused(chain), 0

shown = run(exe, '--show --path "'site'" --path "'shipped'" 1403')
call check 'the chain''s own 1403 is the one read', pos('lines-inch        8', shown) > 0, 1
call check 'a base still comes from the shipped part', pos('base-line.dev)', shown) > 0, 1

call writeDev work, 'unknown', good';colour = blue'
call check 'an unknown field is refused', saysAbout(exe, work, 'unknown', 'not a field of any device'), 1

call writeDev work, 'colsonline', good';columns = 2'
call check 'a page field on a line device is refused', saysAbout(exe, work, 'colsonline', 'not a field of a line device'), 1

call writeDev work, 'short', 'class = line;direction = ltr;reorder = no'
call check 'a missing required field is refused', saysAbout(exe, work, 'short', 'is required of a line device'), 1

/* What the formatter asks a device for is typed: a size and a unit, a count,
   a boolean, a list of fonts (design.md section 4.1). A formatter laying out
   a page should not be parsing "13.2i" again, and the fixed point is why a
   column of 66 lines ends where the arithmetic says it does. */
geom = run(exe, '--geometry "'shipped'" 1403')
call check 'a measurement is a size and a unit', pos('page-width  13.200 INCH', geom) > 0, 1
call check 'a4 is in millimetres, not converted', pos('MILLIMETRE', run(exe, '--geometry "'shipped'" a4')) > 0, 1
call check 'a count comes back as a number', pos('lines-inch  6', geom) > 0, 1
call check 'reorder is a boolean', pos('reorder no', geom) > 0, 1
call check 'a line device is asked for no fonts', pos('fonts', geom), 0
call check 'a page device lists its fonts in order',,
    pos('font Times-Roman', run(exe, '--geometry "'shipped'" letter')) > 0, 1

/* A field the formatter asks for and the description does not state is a
   mistake to report, never a value to invent, and the report names the
   chain that was read. */
asked = run(exe, '--ask "'shipped'" 1403 columns')
call check 'asking for a field not stated is refused', pos('does not state it', asked) > 0, 1
call check 'the refusal names the chain read', pos('1403 -> base-line', asked) > 0, 1
call check 'a cell width comes back in cells',,
    pos('132.000 CELL', run(exe, '--ask "'shipped'" 1403 line-length')) > 0, 1

/* Loading is what a formatter does, and a refusal reaches it whole. An
   exception message holds 200 characters on this compiler, so the refusals
   go through the diagnostics service: the test holds the last of them, which
   is far past that cut, and the service's own count of what the message
   alone would have carried. */
loaded = run(exe, '--load "'work'" good')
call check 'loading a device that passes says so', pos('loaded good, class line', loaded) > 0, 1

cut = run(exe, '--load "'work'" short')
call check 'loading a refused device reports it', pos('is refused:', cut) > 0, 1
call check 'the first refusal is there', pos('lines-inch is required', cut) > 0, 1
call check 'the last refusal is there too', pos('carriage-control is required', cut) > 0, 1
call check 'the whole text is past an exception message', cut~length > 600, 1

call writeDev work, 'loopa', 'class = line;like = loopb'
call writeDev work, 'loopb', 'class = line;like = loopa'
call check 'a like cycle is refused', saysAbout(exe, work, 'loopa', 'is a cycle'), 1

call writeDev work, 'orphan', 'class = line;like = nosuchbase'
call check 'a like naming nothing is refused', saysAbout(exe, work, 'orphan', 'no directory searched'), 1

call check 'a device that is not there is refused', saysAbout(exe, work, 'absent', 'no description named'), 1

call cleanUp work
exit 0

/* 1 where checking that one description says the text, 0 where it does not. */
saysAbout: procedure
    use strict arg exe, dir, name, text
    out = run(exe, '"'dir'"' name)
    if pos(text, out) > 0 then return 1
    return 0

/* How many of a run's descriptions were refused. */
refused: procedure
    use strict arg out
    do line over out~makeArray('0A'x)
        if pos('description(s),', line) > 0 then do
            parse var line . 'description(s),' count 'refused'
            return count~strip + 0
        end
    end
    return -1

okLine: procedure
    use strict arg out, name
    do line over out~makeArray('0A'x)
        if line~strip == 'ok' name then return 1
    end
    return 0

/* 1 where --show prints the field with the file it came from. */
hasLine: procedure
    use strict arg out, field, file
    do line over out~makeArray('0A'x)
        if line~strip~abbrev(field' ') | line~strip == field then
            if pos(file')', line) > 0 then return 1
    end
    return 0

/* A description written a line to a line, from parts separated by ';'. */
writeDev: procedure
    use strict arg dir, name, text
    stream = .Stream~new(dir || .File~separator || name || '.dev')
    stream~open('write replace')
    do part over text~makeArray(';')
        if part~strip \== '' then stream~lineOut(part~strip)
    end
    stream~close
    return

changed: procedure
    use strict arg text, from, to
    return text~changeStr(from, to)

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

/* The work directory and the site library inside it. SysFileTree with 'F'
   lists files and not directories, so a subdirectory is removed after its
   files, and SysRmDir of a directory still holding one would fail quietly. */
cleanUp: procedure
    use strict arg dir
    if \ .File~new(dir)~exists then return
    call SysFileTree dir || .File~separator || '*', 'junk.', 'FOS'
    do i = 1 to junk.0
        call SysFileDelete junk.i
    end
    call SysFileTree dir || .File~separator || '*', 'subs.', 'DO'
    do i = subs.0 to 1 by -1
        call SysRmDir subs.i
    end
    call SysRmDir dir
    return

::requires '../testlib.cls'
