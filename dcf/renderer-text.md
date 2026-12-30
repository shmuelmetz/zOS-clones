# The text renderer

The first of the four output formats, and the one the others are measured
against: section 5 of [document-processor.md](document-processor.md) says to
write it first, "because it is the easiest to compare with real output".
Comparing with real output is its purpose. A document formatted here and the
same document formatted by the original should differ in nothing a reader can
see, and where they differ the difference should be a stated one.

This is a specification. It says what can be observed from outside the
program and nothing about how the program is built (framework.md section 8.2).
Where it states a constraint it is because a user, a document or a test may
rely on it.

## 1. What the output is

**A sequence of lines of characters.** Not glyphs, not an image of a page.
Every line the formatter composed appears once, in order.

**The characters are the document's own.** A character reaches the output as
the character the document had, resolved through section 3.1 of
document-processor.md where it was written as a reference. Nothing is
transliterated, folded, or replaced by an approximation.

**The output is written in the code page the device names.** The `code-page`
field of the logical device (device-description.md section 2.1) decides it.
There is no default: a device that names no code page is refused, naming the
device and the field, as the code page service requires
([codepage/README.md](../codepage/README.md)).

**Nothing is substituted for a character the code page cannot hold.** The run
reports the code point, the line and column where it stands, the code page,
and the document position it came from, and that is a failure to render, not a
warning with a question mark in the text. Silent substitution is the error
this project exists to avoid; a reader cannot see what was lost.

## 2. Horizontal placement

**Spaces, never tabs.** Horizontal position is expressed by space characters
alone. A tab in the output would make the text depend on somebody's tab stops,
and two readers would see different columns.

**The formatter has already justified.** The renderer adds no spacing of its
own and removes none: the line it is handed is the line it writes.

**A cell is what the device counts.** Where the device is a character device,
the line-length field is in characters, and what occupies a cell is a grapheme
cluster: a combining mark joins the cluster before it and occupies no cell of
its own (design.md section 2.3 fixes the counting; this states that the text
output obeys it).

## 3. Order and direction

**A text file has no presentation of its own.** A program presents it -- a
terminal, an editor, a pager, a printer -- and those programs differ: some
apply the Unicode bidirectional algorithm to what they are given, and some
write the characters out in the order they arrive. Nothing in the text says
which will happen, and the renderer cannot discover it, so it is stated by
the device: `reorder` (device-description.md section 2.1) says whether the
device will take text in logical order and do the reordering itself, or
whether it must be handed text already in visual order.

| `reorder` | What the output holds |
|---|---|
| `yes` | **logical order** -- the document's own order. The presenting program applies the algorithm |
| `no` | **visual order** -- the renderer applies the algorithm and writes the result |

**The failure this avoids is reordering twice.** A right-to-left line written
in visual order and then reordered again by a terminal that has its own
algorithm is presented backwards, and the text that is hardest to read is the
text that is nearly right. The field exists so that the question is answered
once, by whoever knows the destination, rather than guessed by the program.

**What follows for each order.**

- In **visual order**, mirroring is applied: a character with the Unicode
  `Bidi_Mirrored` property is written in its mirrored form where the algorithm
  places it in a right-to-left run. The isolates and overrides do not appear;
  what the output carries is the reordering they asked for.
- In **logical order**, mirroring is not applied, because the presenting
  program will do it, and the character written is the character the document
  had. A span that overrode the base direction is written with the Unicode
  isolate characters that express it, since those characters are the only way
  the presenting program can be told; a document that used the deprecated
  embedding and override characters is still written with isolates, which is
  a documented difference and is reported once.

Neither order is refused and neither is a fallback. A device that states
neither is refused, naming the device and the field, as section 4 of
device-description.md requires of every field.

## 4. The page

A line device has a page length, and the formatter has already placed the
headings, the footings and the footnotes. What the renderer adds is where one
page ends.

**A page ends with a form feed, U+000C**, where the device's
`carriage-control` is `none` (Shmuel, 29 December 2026: "use FF"). Where
there is a control byte, the page is ejected by the control byte at the head
of the next line, in the convention the field names, and no form feed is
written. Both are files: what differs is whether the eject is a character in
the text or the line's control byte. It is written after the last line of a page and before the first line
of the next, so a file of n pages holds n-1 form feeds: the last page ends at
the end of the file, and a trailing form feed would eject a blank sheet on
printers that honour it.

**A short page is not padded.** Where the text of a page ends before the page
length, the form feed ends it; blank lines are not written out to fill the
page. This follows the rule in section 6 that no trailing blanks are written:
trailing blank lines are the same thing a line at a time, they differ between
implementations, and they make two renderings of the same document compare
unequal for no reason a reader could see.

## 5. What text cannot hold

Fonts, sizes, colours, rules and the structure the tag record carries have no
expression in a text file. The renderer **ignores the tag record**, except in
diagnostics, which is what section 4 of document-processor.md already says of
it.

Ignoring is not the same as losing: the model still holds all of it, and
another renderer writes it. What this renderer may not do is pretend. It
writes no markup of its own invention -- no asterisks for a heading, no
underscores around a term, no indentation that the formatter did not place.
A text rendering is the text.

## 6. What a reader may rely on

- **No trailing blanks.** A line is written up to its last non-blank
  character. Trailing blanks are invisible, differ between implementations
  and break every comparison a test makes.
- **A blank line is a blank line**: a line the formatter composed as empty is
  written as an empty line, not omitted.
- **The last line ends.** The output's final line carries a line ending like
  every other, in the form section 7 gives, so that a file is a whole number
  of lines.
- **The same input gives the same output.** Nothing in the text output depends
  on the clock, the locale of the machine, or the order of a hash table.

## 7. Line endings, overstrike, and what is still open

**A line ends as the device says.** The `nl` field (device-description.md
section 2.1) says what delimits a line: a character in the data -- `cr`,
`crlf`, `lf`, `nel` or `nl` -- or `record`, where the file system keeps the
boundary, as a z/OS data set of fixed-length records does, and the renderer
writes nothing to end a line. The output is a file either way (Shmuel, 29
December 2026: "an output stream to a printer is still going to a file"), and
`record` says where the boundary is kept and nothing about what the
destination is. There is no default, as there is no
default for any field. `nel` is U+0085; `nl` is the X'15'
newline of an EBCDIC stream and of the data stream some SNA and 3270 devices
take, and it means nothing in a code page that is not EBCDIC, so a
description that asks for it with an ASCII-family page is refused, naming the
field, the value and the code page. A document moved between the four
platforms is formatted for the device it is going to, which is what makes the
choice the device's rather than the build's.

**Overstrike is done the way the device says, and only one way.** Where the
device has a control byte, a line is overprinted by writing it again headed
by the byte that says do not advance, in its carriage-control convention,
which is how the original underscores on a 1403; `bs` beside it is refused,
since a description that states both has not said which. Where
`carriage-control` is `none`, `bs` says what a backspace does at the
destination, `destructive` or `nondestructive`:

| `bs` | What the renderer writes |
|---|---|
| `nondestructive` | backspace sequences, as the original does: the character, a backspace, and the character that overstrikes it. This is how underscoring reaches paper |
| `destructive` | no backspaces at all. There a backspace erases, so an overstrike would delete the character it was meant to mark, and the document's underscoring is reported once as something this destination cannot carry |

The report names the destination and the construct, and the text is written
without it. Nothing is invented in its place: no run of underscores on the
next line, no underscore characters around the word.

**Revision codes are not a question here.** The revision character a changed
line carries stands in the margin the formatter placed it in; it is an
ordinary character in an ordinary column of the composed line, and the
renderer writes it as it writes the rest. Whether a document is formatted with
revision codes at all is the document's business and the command's, and it
does not depend on the device or on the output format.

## 7.1 Still open

1. Nothing of the text renderer's own. How a page ends and how a line is
   overprinted are the control byte's where there is one (Shmuel, 29
   December 2026), and section 4 and this section now say so; which codes a
   convention uses belongs to the convention, not here. What the renderer
   writes is a file in every case, differing in what delimits a line and
   whether each line is headed by a control byte.
2. What remains is the PDF renderer's and is listed where it belongs: how a
   font is named, and the shaping that goes with it (design.md section 5).
   `code-page` was settled on 29 December 2026 and is no longer among them:
   it is a field of a `line` device and of a `none` device, and refused on a
   `page` device, which writes glyphs encoded by their font and has no page
   its text is written in ([devices/README.md](devices/README.md)).

## 8. Testing

Section 6 of document-processor.md governs. What is specific here: a text
rendering is comparable character by character, so every test of this renderer
is an exact comparison against a stated expected file, never a resemblance.
Where a document from the original is available with its printed output, that
pair is the test, and a difference is either a defect or a documented
difference -- never an adjustment to the expectation.
