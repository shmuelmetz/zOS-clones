/* wylfixture.cls -- WYLBUR edit format blocks for the test suite, encoded by
   the tools repository's own ooRexx encoder.

   The point of the fixture is independence: the Ada decoder under test and
   the encoder that writes these blocks are separate implementations of
   G. Postpischil's (z"l) format, and holding them to each other is what makes
   a passing test mean something. The encoder is wylbur.cls in the tools
   repository (written by Claude (Opus 5.5) for Shmuel, 9 December 2026);
   wylbur.py there is its parallel, and these tests used that until
   28 December 2026, when Shmuel asked "python?". ooRexx does the job, so the
   suite no longer needs a Python interpreter for its WYLBUR cases.

   The text is converted to EBCDIC here from codepage/tables/037.tbl, the
   table this repository generates from IBM's own registration file. That is
   data, not the code under test. A character the page cannot hold is refused,
   not substituted.

   wylbur.cls is loaded by ::requires, which ooRexx resolves when a program is
   loaded, so a path known only at run time cannot be required from here. The
   encoding therefore runs in a small program written beside the fixture and
   run with rexx -- the same shape the Python helper had, in ooRexx. Where the
   tools repository is not on this machine, makeWylbur returns 0 and the
   caller skips its WYLBUR cases with a message. The directory comes from the
   TOOLS_SRC environment variable, and otherwise from the tools repository
   beside this one.

   Written with LLM assistance from Claude (Opus 5), 28 December 2026.
   License: MIT, with the repository. */

::routine toolsSrc public
  src = value('TOOLS_SRC', , 'ENVIRONMENT')
  if src \== '' then return src
  return .File~new(.File~new('.')~absolutePath || '/../../../tools/src')~absolutePath

/* The 037 table, reversed: a code point -> the octet that carries it. */
::routine ebcdicOf public
  use strict arg text, tablePath
  map = .directory~new
  s = .Stream~new(tablePath)
  s~open('read')
  /* The table's architectural level, its first line and part of the
     structure: a reader that met a level it does not know would read the
     rest by guesswork. */
  level = strip(s~linein)
  if \level~caselessEquals('zosclones-codepage-table 1') then do
    s~close
    raise syntax 93.900 array(tablePath 'is not a code page table of level 1:',
                              'its first line is "'level'"')
  end
  do while s~lines > 0
    line = strip(s~linein)
    if line == '' | line~left(1) == '#' then iterate
    parse var line octet point
    if point~caselessEquals('undefined') then iterate
    map[point~upper] = x2c(octet)
  end
  s~close
  out = .mutableBuffer~new
  do i = 1 to text~length
    key = right(d2x(text~subchar(i)~c2d), 4, '0')
    if \ map~hasIndex(key) then return .nil
    out~append(map[key])
  end
  return out~string

/* Write WYLBUR blocks for the given lines, each (number in thousandths, ASCII
   text), in number form 'F' or 'H'. Returns 1, or 0 where the encoder is not
   on this machine. */
::routine makeWylbur public
  use strict arg path, numform, lines, tablePath
  src = toolsSrc()
  if \ .File~new(src || '/wylbur.cls')~exists then return 0

  work = .File~new(path)~parent
  script = work || '/wylenc.rex'
  s = .Stream~new(script)
  s~open('write replace')
  s~lineout('/* Written by tests/pds/wylfixture.cls; deleted after the run. */')
  s~lineout('lines = .array~new')
  do n = 1 to lines~items
    text = ebcdicOf(lines[n][2], tablePath)
    if text == .nil then do
      deleted = .File~new(script)~delete
      return 0
    end
    s~lineout("lines~append(.array~of(" || lines[n][1] || ", x2c('" || ,
              c2x(text) || "')))")
  end
  s~lineout("blocks = wylEncode(lines, 3156, '" || numform || "')")
  s~lineout('if blocks[1] == .nil then do')
  s~lineout("    say 'refused:' blocks[2]")
  s~lineout('    return 1')
  s~lineout('end')
  s~lineout("out = .Stream~new('" || path || "')")
  s~lineout("out~open('write replace')")
  s~lineout('do b over blocks[1]')
  s~lineout('    out~charout(b)')
  s~lineout('end')
  s~lineout('out~close')
  s~lineout('return 0')
  s~lineout("::requires '" || src || "/wylbur.cls'")
  s~close

  address system 'rexx "' || script || '"' with output stem o. error stem e.
  status = rc
  deleted = .File~new(script)~delete
  if status \== 0 then return 0
  if \ .File~new(path)~exists then return 0
  return 1
