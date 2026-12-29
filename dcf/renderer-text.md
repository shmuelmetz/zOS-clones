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

**The output is in visual order.** The text renderer applies the Unicode
bidirectional algorithm and emits the result, because a terminal or a text
file has no algorithm of its own and will display what it is given, left to
right. This is the one renderer that must reorder.

**Mirroring is applied.** A character with the Unicode `Bidi_Mirrored`
property is written in its mirrored form where the algorithm places it in a
right-to-left run.

**Isolates and overrides do not appear in the output.** They were read as
spans; what the output carries is the reordering they asked for, not the
control characters.

**A device that will not take reordered text is refused**, naming the device:
`reorder` is the device's answer to this question (device-description.md
section 2.1), and a text renderer that may not reorder cannot honestly write
right-to-left text.

## 4. The page

A line device has a page length, and the formatter has already placed the
headings, the footings and the footnotes. What remains observable is how one
page is separated from the next, and that is section 7's first question.

**Every page has the same number of lines** where the device states a page
length, counting the lines the formatter placed, so that a page of a document
and a page of the original line up when compared.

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
  every other, so that a file is a whole number of lines.
- **The same input gives the same output.** Nothing in the text output depends
  on the clock, the locale of the machine, or the order of a hash table.

## 7. Requirement questions (his)

These are observable, so they belong in a specification, and they are not
mine to settle.

1. **How a page ends.** A form feed (U+000C) between pages, a run of blank
   lines to the page length, or nothing at all, with the choice available to
   the user. A form feed is what a line printer took and what most pagers
   still understand; blank lines are what makes a file comparable line for
   line with a listing. The recommendation is a form feed by default, since
   the blank-line form can be had by setting a page length no smaller than
   the page, and the reverse is not true.
2. **Underscoring and overstrike.** The original can underscore on a line
   device by writing a backspace and an underscore, and that is how its text
   output looks on paper. A text file holding backspaces is hostile to every
   modern reader of it. The recommendation is to write no overstrike and to
   report once that the document asked for underscoring the output cannot
   carry, with an option for the user who wants the original's octets.
3. **Revision codes.** The original prints a revision character in the margin
   of a changed line. The margin is available in a text file, so this one can
   be carried faithfully; the question is whether it is on by default.
4. **Line endings.** The platform's own, or stated by the user, or always one
   form. A document moved between the four platforms is the case that decides
   it.

## 8. Testing

Section 6 of document-processor.md governs. What is specific here: a text
rendering is comparable character by character, so every test of this renderer
is an exact comparison against a stated expected file, never a resemblance.
Where a document from the original is available with its printed output, that
pair is the test, and a difference is either a defect or a documented
difference -- never an adjustment to the expectation.
