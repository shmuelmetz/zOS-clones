#!/usr/bin/env rexx
/* t-devices.rex -- the device descriptions we ship, and the refusals of
   dcf/device-description.md section 4.

   The shipped descriptions are checked as they stand, so that a file edited
   without its specification is a failing test and not a surprise in a
   formatter. The refusals are checked against descriptions written here, each
   wrong in one way, because a refusal nobody has seen fire is a comment.

   Two of these cases are mistakes that were actually made and corrected on
   29 December 2026: a 1403 given a newline character, and a 1403 that
   inherited a bs from its base.

   Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
   (Shmuel), 29 December 2026. License: MIT, with the repository. */

sep = .file~separator
shipped = '..'sep'..'sep'dcf'sep'devices'
scratch = 'tmp-devices'
call SysMkDir scratch
dirs = .array~of(scratch)

/* The nine we ship. base-line is a base: partial on purpose, so it is asked
   only what a base is asked. */
call check 'the shipped 1403 passes',          deviceCheck('1403', .array~of(shipped))~items, 0
call check 'the shipped text passes',          deviceCheck('text', .array~of(shipped))~items, 0
call check 'the shipped terminal passes',      deviceCheck('terminal', .array~of(shipped))~items, 0
call check 'the shipped letter passes',        deviceCheck('letter', .array~of(shipped))~items, 0
call check 'the shipped a4-landscape passes',  deviceCheck('a4-landscape', .array~of(shipped))~items, 0
call check 'base-line is not a device',        (deviceCheck('base-line', .array~of(shipped))~items > 0), 1
call check 'base-line passes as a base',       deviceCheck('base-line', .array~of(shipped), 1)~items, 0

/* What a field inherited remembers: the 1403 takes left from its base, and
   says so, which is what --show-device is for. */
res = deviceResolve('1403', .array~of(shipped))
call check 'an inherited field names its file', res['origin']['left'], 'base-line.dev'
call check 'a stated field names its own file', res['origin']['line-length'], '1403.dev'
call check 'the chain is the device then its base', res['chain']~toString('l', ' '), '1403 base-line'

/* A complete line device, to vary one field at a time. */
good = 'class = line;lines-inch = 6;page-width = 8.5i;page-length = 11i;' || -
       'line-length = 80c;bind = 0i;top = 0i;bottom = 0i;left = 0i;right = 0i;' || -
       'direction = ltr;reorder = no;code-page = 8859-1;nl = lf;' || -
       'carriage-control = none;bs = destructive'

call writeDev scratch, 'good', good
call check 'a complete line device passes', deviceCheck('good', dirs)~items, 0

/* Overprinting is done one way. A control byte and a backspace together is
   the description saying it twice and differently, and is refused; either
   alone is a device. A line feed beside a control byte is not a conflict at
   all: an ANSI print file on a byte-stream system is exactly that. */
call writeDev scratch, 'both', changed(good, 'carriage-control = none', 'carriage-control = ansi')
call check 'bs beside a carriage control is refused', refusedFor('both', dirs, 'two ways to overprint'), 1

call writeDev scratch, 'asa', changed(changed(good, 'carriage-control = none', 'carriage-control = ansi'), ';bs = destructive', '')
call check 'a line feed with a control byte passes', deviceCheck('asa', dirs)~items, 0

call writeDev scratch, 'recs', changed(changed(good, 'carriage-control = none', 'carriage-control = machine'), ';bs = destructive', ';nl = record')
call check 'records with a control byte pass', refusedFor('recs', dirs, 'two ways'), 0

call writeDev scratch, 'neither', changed(good, ';bs = destructive', '')
call check 'a line device that says neither is refused', refusedFor('neither', dirs, 'bs is required'), 1

call writeDev scratch, 'ebcdic', changed(good, 'nl = lf', 'nl = nl')
call check 'nl = nl with an ASCII page is refused', refusedFor('ebcdic', dirs, 'EBCDIC'), 1

call writeDev scratch, 'ebcok', changed(changed(good, 'nl = lf', 'nl = nl'), 'code-page = 8859-1', 'code-page = 037')
call check 'nl = nl with 037 passes', deviceCheck('ebcok', dirs)~items, 0

call writeDev scratch, 'bare', changed(good, 'page-width = 8.5i', 'page-width = 8.5')
call check 'a measurement without a unit is refused', refusedFor('bare', dirs, 'carries no unit'), 1

call writeDev scratch, 'cells', 'class = page;lines-inch = 6;page-width = 80c;' || -
  'page-length = 11i;bind = 0i;top = 1i;bottom = 1i;left = 1i;right = 1i;' || -
  'columns = 1;rotation = 0;direction = ltr;fonts = Courier;reorder = yes'
call check 'cells on a page device are refused', refusedFor('cells', dirs, 'character cells'), 1

call writeDev scratch, 'unknown', good';colour = blue'
call check 'an unknown field is refused', refusedFor('unknown', dirs, 'not a field of any device'), 1

call writeDev scratch, 'colsonline', good';columns = 2'
call check 'a page field on a line device is refused', refusedFor('colsonline', dirs, 'not a field of a line device'), 1

call writeDev scratch, 'short', 'class = line;direction = ltr;reorder = no'
call check 'a missing required field is refused', refusedFor('short', dirs, 'is required of a line device'), 1

call writeDev scratch, 'loopa', 'class = line;like = loopb'
call writeDev scratch, 'loopb', 'class = line;like = loopa'
call check 'a like cycle is refused', refusedFor('loopa', dirs, 'is a cycle'), 1

call writeDev scratch, 'orphan', 'class = line;like = nosuchbase'
call check 'a like naming nothing is refused', refusedFor('orphan', dirs, 'no directory searched'), 1

call check 'a device that is not there is refused', refusedFor('absent', dirs, 'no description named'), 1

/* The condition deviceLoad raises, since a formatter asks for the device and
   must not be handed a half-read one. */
raised = 0
signal on user DEVICE name caughtDevice
call deviceLoad 'short', dirs
signal afterLoad
caughtDevice:
raised = 1
afterLoad:
call check 'loading a refused device raises', raised, 1

call SysFileTree scratch || sep || '*', 'junk.', 'FO'
do i = 1 to junk.0
  call SysFileDelete junk.i
end
call SysRmDir scratch
exit 0

/* A description written a line to a line, from words separated by blanks in
   the caller's string: each 'name = value' is one line. */
::routine writeDev
  use strict arg dir, name, text
  path = dir || .file~separator || name || '.dev'
  call SysFileDelete path
  s = .stream~new(path)
  s~open('write replace')
  do part over text~makeArray(';')
    if strip(part) \== '' then s~lineOut(strip(part))
  end
  s~close
  return

/* 1 where one of the refusals holds the text, 0 where none does. */
::routine refusedFor
  use strict arg name, dirs, text
  do line over deviceCheck(name, dirs)
    if pos(text, line) > 0 then return 1
  end
  return 0

::routine changed
  use strict arg text, from, to
  return text~changeStr(from, to)

::requires '../testlib.cls'
::requires '../../dcf/src/devices.cls'
