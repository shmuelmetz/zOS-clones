# `.WF`: writing lines, and reading them back

The control word a document uses to build a file while it is being formatted,
and to read that file in again on the next pass.

Drafted by Claude (Opus 5) for the zOS-clones project, 30 December 2026, as the
last control word of step 1's family "imbedded and written files (`.IM`,
`.AP`, `.DD`, `.WF`)" ([document-processor.md](document-processor.md) section
7). `.IM`, `.AP` and `.EF` are in [input-stack.md](input-stack.md); `.DD` is a
resolver and a set of named streams, decided in
[script-command.md](script-command.md) sections 2.2 and 2.3; and the two-pass
*mechanism* behind `.WF` is [design.md](design.md) section 1.5. What had no
document is the control word itself.

Grounded in one manual, read for this document on 30 December 2026: the
*SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0, the level this
project targets), `.WF [Write to File]` at page 428, from the extracted text
in the manuals catalogue (`%LOCALAPPDATA%\manuals\z_OS_V3R2.text\`). Where this
document says "the original", that is what it means.

## 1. The forms

```
.WF [n | ON | OFF | line | TAG | IMBED | ERASE]
```

| Form | What it does |
|---|---|
| `n` | writes the next `n` input lines; `n` omitted is 1 |
| `line` | writes that line |
| `ON` | writes every line until `.WF OFF` |
| `OFF` | ends an `ON`, or an `n` not yet exhausted |
| `TAG` | writes every line until the end tag matching the start tag that began it |
| `IMBED` | reads the written lines back |
| `ERASE` | empties what has been written |

The target is the `written` stream (script-command.md section 2.3), whose
file-id is `DSMUTWTF` unless `.DD` has bound another; a document that binds
more than one writes different groups of lines to different files.

**`.WF OFF` must stand alone on its line**, with a blank between the control
word and the parameter and no control word modifier. That is the original's
rule, and this implementation keeps it rather than being clever: a document
that writes `.WF OFF` inside a longer line means to *write* those characters,
and guessing otherwise would silently end a block the document meant to
continue.

**While lines are being written, every `.WF` but `.WF OFF` is ignored**, and
no `.WF` is itself written. So a block cannot nest, and the `IMBED` and
`ERASE` forms inside a block are text like any other line.

## 2. What is written

A line is written **after input translation, symbol substitution and tag
processing** -- not as it was typed. What reaches the file is what the
formatter made of the line, short of formatting it.

Two consequences the original states and this keeps:

1. **Substitution happens on the way in, and may happen again on the way
   out.** If substitution is on when the lines are written, they are written
   substituted; if it is on when they are imbedded, any reference that
   survived the first substitution is resolved then. A document that wants a
   reference to reach the file intact writes it with substitution off
   ([substitution.md](substitution.md) section 1).
2. **Tags want turning off round a block that contains them**, with
   `.GS TAG OFF` before the `.WF ON` and `.GS TAG ON` after the `.WF OFF`,
   unless the `TAG` form is used -- which does it itself, and is why that
   form exists.

**A file in use cannot be written.** A file-id that `.IM` or `.AP` is reading
is refused, and a file ended by `.EF` without `CLOSE` is still in use
(input-stack.md section 4). The refusal names the file-id and the line that
opened it, which is design.md section 7's rule for this check.

## 3. Reading it back

`.WF IMBED` is the reason the facility exists: a table of contents written
while the headings go past, imbedded at the front of the document on the next
pass. What it reads is the sequence **the previous pass** left, and `.WF`
appends to the sequence **this pass** is building; at the pass boundary the
one just built becomes the previous. On the first pass there is no previous
sequence and the imbed reads nothing, which is why a document with a table of
contents needs two passes.

That is design.md section 1.5, not a second mechanism, and this document adds
nothing to it. `.WF ERASE` empties the sequence being built.

## 4. Where this implementation differs

1. **One rule for what a write does to what was there, and the host's file
   system has no say in it.** The original has two: data is "added after any
   existing data in the file, unless DSMUTWTF has been associated with a
   member of a partitioned data set", where it replaces the member; and in
   MVS the behavior of `ERASE` and `IMBED` turns further on the `DISP` of the
   allocation, `MOD` keeping what was there. Here the workspace holds a
   sequence per pass and the **file is written once, from the sequence left at
   the end of the last pass** (design.md section 1.5), so there is nothing for
   a disposition to vary. A document that relied on `DISP=MOD` to accumulate
   across runs was relying on JCL, which this implementation does not have;
   what it can rely on is the sequence, which is the same on every host.
2. **Whether a stream may be pointed at an ordinary file is the command's
   decision**, `redirect=yes|no` with the default `no`, as the original's
   `DDUT`/`NODDUT` had it (script-command.md section 2.3). `.WF` is the
   control word that makes this matter most, since it writes.
3. **The written lines are characters.** The original writes EBCDIC records
   of the file's own length; here a sequence of lines goes to the record I/O
   service, whose code page and record format come from the destination, so a
   document that writes Hebrew gets Hebrew back when it imbeds.
4. **The table of contents is not a second mechanism.** In the original it
   has its own file-id, `DSMUTTOC`, and its own control words; here it is the
   same two-sequence workspace as `.WF` (design.md section 1.2.2 and the
   `Working_Files` table), so what differs between them is which stream they
   name, not how they work. The original's sixth utility file-id,
   `DSMUTCTF`, is STAIRS/VS CTF output, which `.SO` writes and this project
   does not implement.

## 5. What is not settled here

Named so that nobody takes the silence for a ruling.

1. What `.WF IMBED` reads when the same pass has already written to the file.
   design.md section 5 item 6 already names this one, and it stays open here
   for the same reason: the two-sequence rule is this design's answer, the
   manual does not settle it, and a document that writes and imbeds within one
   pass is the case that would test it.
2. What `.WF n` counts when one of the lines it is counting imbeds a file --
   the same question [substitution.md](substitution.md) section 4 leaves open
   for `.SU n`, and it should get the same answer, whatever that is.
3. Whether `.WF TAG` is bounded by the matching end tag even where the start
   tag's element is ended some other way (design.md section 3.1, where a block
   tag's end is decided). The original assumes the end tag arrives; this
   implementation does not yet say what happens when the element ends without
   one.
