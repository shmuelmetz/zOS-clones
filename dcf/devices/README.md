# The shipped device descriptions

The descriptions this project ships, as the `Devices` library of
[device-description.md](../device-description.md) section 3. A site's own
descriptions go in front of these in the chain; nothing here has to be edited
to correct a device a shop actually has.

| File | Class | For |
|---|---|---|
| `base-page.dev` | page | the base the page descriptions start from; not meant to be named directly |
| `letter.dev` | page | US letter, portrait |
| `letter-landscape.dev` | page | US letter, landscape |
| `a4.dev` | page | ISO A4, portrait |
| `a4-landscape.dev` | page | ISO A4, landscape |
| `base-line.dev` | line | the base the line descriptions start from; not meant to be named directly |
| `text.dev` | line | the default for the text renderer: a file read in a pager or an editor |
| `terminal.dev` | line | a terminal, 80 columns and 66 lines |
| `1403.dev` | line | the original's line printer, by the measurements the specification's own example gives |
| `text-crlf.dev` | line | the text device for a destination whose lines end CR LF |

The line devices could be written once `nl` and `bs` were defined
(device-description.md section 2.1): a line device's description is not
complete without them, since they say how a line ends and whether a backspace
overstrikes or erases.

What a 1403 does to the paper is the control byte's: spacing, ejecting a page,
and overprinting a line to underscore it. So it states `carriage-control` and
no `bs`, and the two are refused in each other's company, because a
description that states both has not said how a line is overprinted.

`carriage-control` says nothing about what the destination is. **The output
is a file in every case** (Shmuel, 29 December 2026: "an output stream to a
printer is still going to a file"), so the 1403 here is `nl = lf`: on the
platforms this project targets first, an ANSI print file is a control
character in the first column of a line that ends with a line feed. The same
printer fed from a z/OS data set is `nl = record`, where the record structure
keeps the boundary and nothing in the data delimits it -- one line changed,
which is what a description is for.

`nl = nl` is for a file whose lines end with X'15': an EBCDIC file, a z/OS
Unix file among them, and the data stream of some SNA and 3270 devices
(Shmuel, 29 December 2026). Nothing shipped here is one, so the value has no
description of its own yet; a 3270 written against this would be the first.

`base-line` states none of `nl`, `bs` or `carriage-control`, because those
are what the devices built on it differ in, and a base that guessed would
hand the 1403 a `bs` the specification refuses.

`terminal.dev` says 80 columns. Section 6 of the specification describes that
device as "a terminal of the width the environment reports", which a
description file cannot do: a file holds what it says. The width the
environment reports is a command-level override over this description, and
nothing here invents a mechanism for it.

**A landscape page is a rotation, not a swapped sheet.** `rotation = 90` is
how the specification describes landscape (section 2.1), so the sheet keeps
its own measurements and the text is placed across it. A description that
swapped `page-width` and `page-length` instead would describe a different
sheet, and a printer loaded with letter paper would be asked for one 11 inches
wide.

## What these files raise, and what is left of it

**The code page service has no UTF-8, and `text.dev` and `terminal.dev` name
it.** The service is nine 8-bit tables -- 037, 1047, 1255, 437, 850, 862,
8859-1, 8859-8, 8859-15 -- each a mapping of 256 octets
([codepage/README.md](../../codepage/README.md)). UTF-8 is not a table of
that shape, and no 8-bit page can hold a document with Hebrew and Latin in
it, which is the document this project exists to format. So the service has
a gap to fill rather than these descriptions having a wrong value in them:
the device says what the output must be written in, and the service is what
has to grow. Two things worth saying when it does. Its rules are untouched --
no default page, nothing substituted -- and for UTF-8 the "character the page
cannot hold" case cannot arise at all, since UTF-8 encodes every code point,
so the refusal of renderer-text.md section 1 simply never fires for this
page.

**`code-page` is not stated here, and now may not be (settled 29 December
2026).** The field's own definition is "the page the output is written in,
where the renderer writes text octets", and a PDF renderer writes PDF syntax
and glyphs encoded by their font: there is no page its text is written in, so
a field stating one would be read by nothing. The field is therefore of a
`line` device and of a `none` device -- a renderer that paginates for itself,
such as DocBook or Markdown, does write a text file -- and `code-page` on a
`page` device is refused like any field a class does not take. What a page
renderer does with the octets of its own syntax and metadata is settled by
the format it writes, not by a device.

**The font list's shape is settled; what a font is named is not.** The value
is names separated by commas, blanks around a name not significant, in the
order the document's font numbers take; an empty name in the list, or an
empty list, is refused. What a name may be -- a family, a file, a size with
it -- is the PDF renderer's to define and is open with shaping (design.md
section 5). `fonts = Times-Roman, Helvetica, Courier` names the PDF base
families and will be whatever that question settles.

## Checking them

    make dcf
    build/dcf/devcheck <repo>/dcf/devices
    build/dcf/devcheck --show <repo>/dcf/devices 1403
    build/dcf/devcheck --path /opt/mysite/devices --path <repo>/dcf/devices 1403
    build/dcf/devcheck --load <repo>/dcf/devices 1403

The first checks every description here against
[device-description.md](../device-description.md) section 4 and names
everything it refuses; the second prints one description's fields with the
file each came from. `make test-dcf` runs the same checks over these files
and over descriptions written wrong on purpose
([tests/dcf/t-devices.rex](../../tests/dcf/t-devices.rex)).

The third form is the `Devices` chain: `--path` once per library, in the
order searched (device-description.md section 3). The first part holding a
name wins, and a later part holding it too is reported as shadowed -- not
refused, since a shop's own 1403 in front of ours is what a chain is for, but
never silent either. A description in one part may still be `like` one in
another, which is how a site overrides two fields of a shipped device and
inherits the rest; `--show` names the whole path each field came from, so a
long chain stays answerable.

`--load` asks for the device the way a formatter does: it raises where
anything is refused, and prints what a handler sees. That is the whole
diagnostic, because the refusals go through the shared diagnostics service
rather than through an exception message, which holds 200 characters on this
compiler -- a description that states no geometry at all has a dozen
refusals and more than a thousand characters to say, and the particulars sit
at the end, which is exactly what a cut would take.

`base-line` is reported as a base rather than as a device. It states no `nl`,
so it states neither `bs` nor `carriage-control`, and a description used as a
base is asked only what its dependents need of it; named as your device, it
is refused for the fields it does not state. That distinction is this
program's, not the specification's, and it is written where the check is made
(dcf/src/devices.ads, `Read`'s `As_Base`).

## Which line ending, on which platform

`text` is `nl = lf` and `text-crlf` is `nl = crlf`. Neither file defaults
anything: each states its own line ending, as every description states every
field its class requires.

**Which of them is used when the command names no device follows the
platform** (Shmuel, 29 December 2026: "make default platform dependent"):
`text` on Linux, macOS and BSD, `text-crlf` on Windows, because a file
written for whoever is at the machine should end its lines the way that
machine's files do. That is a choice between descriptions, not a field
inside one, and it is the only thing in the program that depends on the
platform at all: `Device_Default` has a body per operating system
(dcf/src/posix, dcf/src/windows) and nothing above it asks
([dcf/devices.gpr](../devices.gpr), `TARGET_OS`, defaulting to posix).
`build/dcf/devcheck --default` prints what the program it is part of would
take.

Naming a device overrides it, which is how a document is formatted here for
a reader somewhere else: on Windows, `device=text` comes out with line feeds
for a Linux reader.
