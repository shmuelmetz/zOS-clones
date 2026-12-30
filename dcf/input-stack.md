# The input stack: imbed, append, and end of file

What `Input` ([design.md](design.md) section 1.2.3) holds, what each control
word does to it, and what "the end of a file" means when a file can end in the
middle of itself and be read again from there.

Drafted by Claude (Opus 5) for the zOS-clones project, 30 December 2026, as the
part of the program's step 1
([document-processor.md](document-processor.md) section 7) that
[labels.md](labels.md) section 6 deferred: "which cases require it, and what is
left open without it, belongs to `.EF` and to the input stack, and is specified
with them".

Grounded in one manual, read for this document on 30 December 2026: the
*SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0, the level this
project targets) -- `.AP [Append]` at page 68, `.EF [End of File]` at page 163,
`.IM [Imbed]` at page 208, `.ME [Macro Exit]` at page 245 -- from the extracted
text in the manuals catalogue (`%LOCALAPPDATA%\manuals\z_OS_V3R2.text\`). Where
this document says "the original", that is what it means.

## 1. What is on the stack

A source is a file or a macro. `Input` is a stack of them: the one on top is
being read, and each entry holds its source, the line it has reached and the
open tag. A source is **active** while it is on the stack.

A source leaves the stack in one of four ways, and the four are the subject of
this document: it runs out of lines; `.EF` ends it early; `.AP` replaces it;
or, for a macro, `.ME` ends it ([macros.md](macros.md) section 5).

**A file that is active cannot be opened again.** The original refuses both
`.IM` and `.AP` of a file already active, and `.WF` refuses to write one
(design.md section 7). The refusal names the file-id and the line that opened
it, which is the rule design.md already states for `.WF` and is the same check.

## 2. Imbed: `.IM`

```
.IM file-id [token ...]
.IM (filename) [token ...]
.IM ('filename') [token ...]
```

The named file is pushed and read at once. When it ends, reading continues in
the file underneath, at **the line following the `.IM`**. That is the whole of
the control flow: an imbed is a call, and it returns.

A `filename` in parentheses is the real name of the file; single quotation
marks within the parentheses carry a name that holds lowercase or special
characters. Without them the operand is a file-id -- a name associated with a
file by `.DD`, or, where no `.DD` has run, resolved to a file by the rules of
the environment.

Tokens become `&1`, `&2`, ... and `&0` the count, reset at every `.IM` and
`.AP`; a `%` stands for a token left unset. The family, its fourteen members
and why fourteen is kept are macros.md section 4's, not this document's.

## 3. Append: `.AP`

```
.AP file-id [token ...]
```

The current file is **closed**, and the named file is read in its place. Text
and control words after the `.AP` in the current file are never processed.

So an append is not a call. It is the current source being replaced by
another, and the stack does not grow: whatever was underneath the current file
is what the appended file returns to when it ends.

**The original's warning about a tag at the end of a file is a warning about
this implementation too.** Where a GML tag carries an append request and the
tag is the last line of the file, the original wants a comment line after it,
or the file's own end-of-file condition is reached before the append runs. The
cause is the order of two events on one line, which is a real order here as
well; this implementation runs the append the tag requested before the
file-ending that the same line would cause, and a document that carries the
comment is unharmed by it.

## 4. End of file: `.EF`

```
.EF [CLOSE]
```

`.EF` simulates the end of the current file: the source is taken off the
stack, as if its last line had been read.

**Without `CLOSE` the position is remembered.** The file is left *open but not
active*: it is no longer on the stack, and the next time it is imbedded,
reading begins at the line after the `.EF`, not at the top. With `CLOSE` the
position is forgotten, and the next imbed begins at the top.

**Processing of the line stops at `.EF`.** Where a control word separator and
further control words follow it on the same line, they are not processed.

**In a macro, `.EF` ends every nested source up to and including the file.**
It closes the macro, every macro that called it, and the file those macros
were invoked from -- in the original's words, it "ends nested sources until it
has ended the current file". `.ME` is the narrow one: it ends the current
macro and nothing else. The two are not variants of one thing, and a macro
that wants to return to its caller wants `.ME`.

### 4.1 The profile and the epifile

A `.EF` in the profile divides it. What precedes the `.EF` is processed before
the primary input file; what follows it -- the **epifile** -- is processed
after the primary input file is finished, and **starts on a new page**.

That is the one case where `.EF` is not merely an early end: it schedules the
remainder of the file rather than discarding it.

## 5. Why looping in an imbed file may want `.EF CLOSE`

This closes labels.md section 6 item 3, which left the question here. Both
control words carry the same change-barred remark: looping with labels inside
an imbed file "may require an .EF CLOSE [End of File] control word at the end
of the imbed file in order to explicitly close it".

**The reason follows from section 4, and this reading is ours, not a sentence
of the original's.** A file ended by a plain `.EF` keeps its position. A loop
that imbeds the same file a second time therefore does not read it from the
top: it resumes after the `.EF`, which is usually the end, so the second imbed
reads nothing and the loop does nothing. `CLOSE` is what makes the next imbed
start at the top, and a file meant to be imbedded repeatedly ends with
`.EF CLOSE`.

The `.GO` inside the file is not what requires it; repetition is. A file
imbedded once may end with a plain `.EF` and lose nothing.

## 6. Where this implementation differs

1. **The sixteen-level nesting limit is not inherited, and a settable depth
   replaces it.** The original allows sixteen nested imbeds and no more than
   sixteen active files, and a file left open by `.EF` can reduce the figure.
   Nothing in a document depends on the number: no input means one thing at
   fifteen levels and another at seventeen, and a document that nests deeply
   fails rather than formats differently. What the number does is stop a
   runaway, so a runaway guard is what is kept -- a configurable depth with a
   far larger default, as for a macro's recursion
   (design.md section 2.5). The original's second figure, the count of
   files open at once, disappears with the table it described.
2. **The eight-character file-id is not inherited.** It is the internal name
   the original prints in messages, in trace output and in the identifiers of
   the `NUMBER` option, and its width was a field's. A longer name cannot
   change what an existing document means, since every file-id an existing
   document holds is already eight characters or fewer. A file-id here is
   characters, under the rule in design.md section 2.2, and the one visible
   consequence is that a message naming a file can be wider than the
   original's.
3. **An open-but-not-active file is state, and it is local state.** The
   original's "left open, but not in the list of currently imbedded files" is
   a real third condition between closed and active, and this implementation
   keeps it as one: a file's remembered position lives with `Input` in local
   state (design.md section 1.2.3), so a pass begins with every file closed
   and positions do not carry from one pass to the next. The original's own
   rule that `.DD` closes a file previously ended by `.EF` before redefining
   its file-id is the same state seen from the other side, and it is kept.
4. **Tokens are characters.** `.IM` and `.AP` pass tokens, and a token may be
   a Hebrew word, for the reason macros.md section 6 gives for a macro's.

## 7. What is not settled here

Named so that nobody takes the silence for a ruling.

1. Whether a file's remembered position survives `.DD` naming a *different*
   file-id for the same external file. The original closes the file when the
   file-id is redefined; it does not say what two file-ids for one file do,
   and no document this project has read does it.
2. What the epifile sees of the primary input file's final state. The
   Reference says the epifile starts on a new page and nothing about what
   else survives into it; what an epifile may rely on wants a document that
   uses one.
3. Whether a macro may be appended, as against imbedded. The original's `.AP`
   names a file throughout, and its remark about closing "the current file"
   reads as a file-only control word; this implementation refuses `.AP` in a
   macro until a document shows otherwise, and the refusal names the macro.
