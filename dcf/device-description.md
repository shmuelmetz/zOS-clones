# Device descriptions

What a logical output device is in this implementation, what a description of
one says, where descriptions live, and what happens when one is wrong.

Drafted by Claude (Opus 5) for the zOS-clones project, 28 December 2026, at
Shmuel's "now do the design you left out": [script-command.md](script-command.md)
had said a device description "should be a file the user may write" and left it
there, which is the thing rule 12 forbids -- a known shape with the work
behind it.

Grounded in the *SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0),
"DEVICE: Specify a Logical Output Device" and the three tables that follow it,
read 28 December 2026.

## 1. What the original has, and what it tells us

The original's `DEVICE` option names a **logical** device, not a physical one:
a name such as `TERM`, `1403`, `3820A`, `4250B4` or `PG1A90`, which stands for
a set of formatting decisions. Its tables give, per logical device, exactly
these columns: the intended output device, **lines per inch**, **page size**
(width and length), **margins** (bind, top, bottom) and **line length**; the
page-device table adds the fonts, with the warning that "Mixing different
fonts in a document may cause problems". The devices come in families -- `3820A`,
`3820A90`, `3820A180`, `3820A270`, `3820L`, `3820A4`, `3820B4`, `3820B5` --
which differ in rotation and paper size and agree in everything else.

Those particular families are AFP page printers, and **AFP printers are out of
scope** ([document-processor.md](document-processor.md) section 9), so none of
them is shipped (section 6). What the tables teach is still the whole of
section 2: which measurements a logical device consists of, and that a family
of devices differing in two fields is the normal case.

Three conclusions, and the rest of this file follows from them:

1. A device is **data, not code**. Everything the tables hold is measurements
   and names. A new device is a new row, so in this implementation a new
   device is a new file, and the ones we ship are files of the same kind --
   no built-in table in the program, nothing a user cannot read or copy.
2. The families mean a description must be able to **say what it is like**.
   Eight descriptions that repeat one geometry and differ in rotation is the
   kind of duplication that goes wrong in the eighth copy.
3. "Logical" is the load-bearing word. A description does not drive a printer;
   it tells the formatter how wide the text may be, how tall the page is, and
   what the renderer may assume. What actually prints is the renderer's
   business, and a renderer may refuse a device it cannot serve.

## 2. The file

A description is a text file, one `name = value` per line, `#` beginning a
comment, in the project's own tagged-value style rather than anything new to
learn. Its name is the device's name; its suffix is `.dev`.

    # 1403 -- the line printer, as the original's table has it
    class       = line
    like        = base-line
    lines-inch  = 6
    page-width  = 13.2i
    page-length = 11i
    line-length = 132c
    bind        = 0i
    top         = .5i
    bottom      = .5i
    reorder     = no
    code-page   = 037

**Every measurement carries its unit**, and there are no bare numbers except
counts: `i` inch, `cm`, `mm`, `p` point, `c` character cell, `l` line. A bare
number is refused, naming the field -- because the original's own tables mix
`132` (characters), `6` (lines per inch) and `11i` (inches) in adjacent
columns, and a reader who has to know which is which has been set a trap.

**A character cell is defined, because Unicode makes the obvious reading
wrong.** A width in `c` counts cells, and the number of cells a run of text
occupies is counted thus: a combining mark takes none, a character the Unicode
character database gives East Asian width `W` or `F` takes two, and every
other character takes one. So a pointed Hebrew word takes as many cells as it
has letters, not as many as it has characters, and a text renderer that counted
characters would break the line early by the number of points. The count is over
characters after any normalization the command asked for, which is none by
default. `c` is accepted only where the device's text is in cells at all -- a
`line` device -- and on a `page` device a width in `c` is refused, naming the
field, because there a cell is not a unit of anything. A cell is a unit like
the others and not a count of characters standing in for a width: it becomes a
length only where a fixed-pitch font says what one cell is wide, which is why
a line device, which has no font, measures in cells and lines throughout and
converts to nothing.

### 2.1 The fields

| Field | Of class | What it says |
|---|---|---|
| `class` | all | `line`, `page` or `none` -- `none` for a renderer that paginates for itself, such as DocBook or Markdown |
| `like` | all | the description this one starts from, section 2.2 |
| `lines-inch` | line, page | vertical pitch |
| `page-width`, `page-length` | line, page | the sheet |
| `line-length` | line | the text width, in characters where the device is a character device |
| `bind`, `top`, `bottom`, `left`, `right` | line, page | margins; `bind` is the original's own name for the gutter |
| `columns` | page | how many text columns the page is set in |
| `rotation` | page | `0`, `90`, `180`, `270`: how the text is placed on the sheet, which is how a landscape page is described |
| `direction` | all | `ltr` or `rtl`: the base direction a paragraph takes when the document sets none with `.JD` or `.TD`. DCF has no bidirectional facility; Waterloo SCRIPT's is what those control words are ([document-processor.md](document-processor.md) section 2) |
| `fonts` | page | the fonts available, in the order the document's font numbers take: names separated by commas, blanks around a name not significant, an empty name refused. What a name may be is the PDF renderer's to define and is open with shaping (design.md section 5); the shipped descriptions name the PDF base families |
| `reorder` | all | whether the device may be given text out of order, which decides whether a renderer may stream and which Waterloo SCRIPT's output-direction control word overrides |
| `code-page` | line, none | the page the output is written in, where the renderer writes text octets. Not of a `page` device (decided 29 December 2026): a PDF renderer writes PDF syntax and glyphs encoded by their font, so there is no page the text is written in and a field stating one would be read by nothing. What a page renderer does with the octets of its own syntax and metadata is that renderer's business, settled by the format it writes and not by a device |
| `nl` | line | what delimits a line: `cr`, `crlf`, `lf`, `nel` or `nl` where a character in the data does it, and `record` where the file system does, as a z/OS data set of fixed-length records does. `nl` is the EBCDIC X'15', refused with a code page that is not EBCDIC; it is what an EBCDIC file ends a line with and what some SNA and 3270 devices take in their data stream (Shmuel, 29 December 2026). The output is a file either way (Shmuel, 29 December 2026: "an output stream to a printer is still going to a file"); `record` says where the boundary is kept, not that the destination is something other than a file |
| `bs` | line | what a backspace does at the destination: `destructive`, where it erases, or `nondestructive`, where it moves back a position and the next character overstrikes. It says how a line is overprinted, so it is for a device whose `carriage-control` is `none`: where there is a control byte, the control byte does it |
| `carriage-control` | line | the convention the control byte at the head of each line follows: `ansi`, `machine`, or `none` where there is no such byte. It is how a line is spaced, how a page is ejected and how a line is overprinted. It is independent of `nl`: an ANSI print file on a byte-stream system has a control character in the first column of a line that ends with a line feed, and the same file on z/OS is records with no delimiter in the data |
| `resolution` | page | dots per inch, where a renderer needs it |
| `intended` | all | prose: the physical device this stands for. Documentation, never read by the program |

A field that the class does not take is refused, naming the field and the
class -- `columns` on a `line` device is a mistake worth hearing about, not
something to ignore.

### 2.2 `like`, and why not inheritance of the usual sort

`like = <name>` means: start from that description, then apply the lines
below. One level of mechanism, and the properties that matter are:

  * the base is resolved by the same search as any description (section 3), so
    a shop may override a shipped base by putting its own earlier in the
    chain;
  * a cycle is refused, naming every description in it, because that is a
    typing mistake that otherwise hangs;
  * the depth is bounded (eight, as the imbed nesting is) and the bound is
    reported rather than silent;
  * **what a description inherited is reportable**: `pscript --show-device
    3820A90` prints every field with the file it came from, which is the only
    way a user can answer "why is this page 8.5 inches wide" without reading
    four files, `3820A90` standing here for whatever chain a site has built.

There is no multiple `like`, no overriding of one field by two bases, and no
ordering subtlety to learn. The original's families are a chain, so a chain is
what the design has.

## 3. Where descriptions live

They are members of the `Devices` chain -- one of the library roles of
[script-command.md](script-command.md) section 2 -- so:

    pscript GUIDE dialect=dcf device=1403
    pscript GUIDE dialect=dcf device=1403 \
        libraries.devices=/opt/mysite/devices \
        libraries.devices=/usr/share/pscript/devices

**A chain is written as the option repeated, one library each, in the order
they are searched** (decided 29 December 2026). This file said
`libraries.devices=mysite:shipped` until then, which assumed a separator
character the command specification never named, and no character is a good
one: a colon is a drive letter on Windows, a semicolon is a shell
metacharacter on POSIX, and a comma is a legal character in a file name
everywhere. Repeating the option costs a few keystrokes and has no quoting
trap, no platform difference and nothing to escape. `--show-device` and the
refusals name the part a description came from, so a long chain stays
readable.

The shipped descriptions are a library like any other. A site's own
descriptions go in front of it, which is how a shop corrects the `1403` it
actually has without editing anything of ours, and the first part holding a
name wins as in every other chain, with shadowing reported.

`device=` may also name a **file** outright, by the quoting rule of section
2.2 of the command specification: a user trying out a description does not
have to put it in a library first.

## 4. What is refused, and what is defaulted

**Nothing is defaulted.** A description states every field its class requires,
and a missing one is refused, naming the field, the class and the file. This
follows the code page service, which has "no default page, no substitution"
(codepage/README.md): a document formatted for a device whose page length was
quietly assumed is worse than one that would not format, because the mistake
is discovered after printing.

| Wrong | What happens |
|---|---|
| a required field missing | refused: the field, the class, the file, and if it came through `like`, the chain searched |
| a bare number where a measurement is wanted | refused: the field and the units it may take |
| a field the class does not take | refused: the field and the class |
| `nl = nl` where the code page is not EBCDIC | refused: the field, the value and the code page. X'15' is a newline in EBCDIC and something else everywhere else |
| `code-page` on a `page` device | refused: the field and the class, as any field a class does not take. The question it answers -- what the text's octets are -- is not asked of a renderer that writes glyphs |
| `bs` where `carriage-control` is not `none` | refused: both fields and their values. Overprinting is done one way, by the control byte or by the backspace, and a description that states both has not said which |
| a line device that states neither `bs` nor a `carriage-control` other than `none` | refused: the device, since nothing says how a line is overprinted, and underscoring is the first thing a document asks for |
| an unknown field | refused: the field and the file. An unknown field is a typing mistake or a description from a later version of this program; ignoring it would make both silent |
| a `like` cycle, or one deeper than the bound | refused: every description in the cycle, or the chain and the bound |
| a renderer that cannot serve the device | refused by the renderer, naming the renderer, the device and the field it could not honour -- a PDF renderer has no use for `line-length` in characters, and a text renderer cannot place fonts |

A refusal happens **before any output is written**, which is the rule that a
failed command changes nothing (framework.md section 8, rule 0e) applied here:
the description is read and checked when the run starts, not when the first
page is laid out.

## 5. What a description is good for

A description is read by the formatter, which asks it for geometry and never
for the name of the device, and by the renderer, which may refuse a device it
cannot serve (section 4). Two consequences a user can rely on:

  * the provenance of every field is reportable, which is what
    `--show-device` prints and what the refusals of section 4 name;
  * **no field is renderer-specific.** When a renderer needs something only it
    can use, that is a setting of the document's or a `@`-option (command
    specification, section 4), not a device field that every other renderer
    has to be told to ignore.

The interface this implementation gives it is
[design.md](design.md) section 4.1.

## 6. What we ship

Enough to be honest, not a catalogue of 1980s printers:

| Name | Class | For |
|---|---|---|
| `base-line`, `base-page` | line, page | the bases the rest are `like` |
| `text` | line | the default: the output format section 5 of document-processor.md says to write first |
| `terminal` | line | a terminal of the width the environment reports, and 66 lines |
| `1403` | line | the original's line printer, by its table's measurements |
| `a4`, `letter` | page | plain page devices for the PDF renderer, portrait |
| `a4-landscape`, `letter-landscape` | page | the same sheets, printed landscape: `rotation = 90` |
| `none` | none | for renderers that paginate for themselves |

The page descriptions above exist as files, in
[devices/](devices/README.md), with the base they share. A landscape
description is a `rotation`, not a sheet with its measurements swapped: the
sheet is the sheet, and section 2.1 says rotation is how the text is placed
on it.

`base-line`, `text`, `terminal` and `1403` are in
[devices/](devices/README.md) too, written once `nl` and `bs` existed, since
a line device's description is not complete without them.

The original's **line** devices are added as the tables are transcribed, each
with its `intended` line saying what it stands for. A device nobody can test
is still worth shipping as data -- it is a row in a table, and a user with that
printer can correct it without a build.

The original's **page** devices are not, because they are AFP printers and AFP
printers are out of scope ([document-processor.md](document-processor.md)
section 9). Nothing is lost that matters to the thrust of the work: an
existing document formatted for `3820A` wants a page 8.5 by 11 inches with
stated margins, and `letter` is that page. A site that wants the name `3820A`
to resolve writes a description `like = letter` and has it, which is what
section 3 is for.

## 7. Still to be settled

1. Whether `columns` belongs here at all, or is the document's (`.CD` sets
   columns in the document). It is in the table because the page-device
   families differ in it, but a document that sets columns and a device that
   declares them can disagree, and which wins is a ruling not yet made.
2. The font list's form, which waits on how fonts are named at all -- a
   question for the PDF renderer, not for this file. What is asked *about* a
   font is no longer open: a font's metrics are read through the `fonts`
   library role, and a device naming a font the chain has no metrics for is
   refused, naming the font and each part of the chain searched
   (design.md section 4.2).
3. Whether `terminal` may read the width from the environment at run time,
   which would make one field of one description not data. It probably may,
   but then `--show-device` must say "from the environment" and not a number
   that will be different tomorrow.
