# Labels and branching

What a label is in this implementation, where one can be seen from, and what
`.GO` does when it names one: the two control words a macro or a file needs in
order to loop.

Drafted by Claude (Opus 5) for the zOS-clones project, 30 December 2026, as the
part of the program's step 1
([document-processor.md](document-processor.md) section 7: "DCF control words,
symbols and macros, and the tag mechanism") that [macros.md](macros.md)
section 7 deferred: "a macro that branches needs them, and they belong to the
control-word work rather than to this document".

The components are two, because a label is a position and there are two kinds
of thing to be positioned in. A macro's labels belong to `Definitions`
([design.md](design.md) section 1.2.2), which is where the macro is and which
is carried between passes. A file's labels belong with the input stack in the
local state (section 1.2.3), which is discarded when a pass ends -- a file is
read again on the next pass, and its labels are found again with it.

Grounded in one manual, read for this document on 30 December 2026: the
*SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0, the level this
project targets), `... [Set Label]` at page 60 and `.GO [Goto]` at page 179,
from the extracted text in the manuals catalogue
(`%LOCALAPPDATA%\manuals\z_OS_V3R2.text\`). Where this document says "the
original", that is what it means.

## 1. Setting a label

The control word is three periods, and the label follows them:

```
...label [line]
```

It must be the first control word on the input line, beginning in column one,
and a space after the control word is not required: `... HERE` and `...HERE`
both set the label HERE.

What follows the label on the line is an input line in its own right. The
first nonblank character after the label "is treated as if it were the
beginning of a new input line; it may be a control word or a text line", so a
label may stand alone on its line or may label the line that does the work.
The original adds one restriction, which this implementation keeps because it
is how a label is told from the text after it: text associated with a label
cannot begin with blanks.

## 2. What a label can be seen from

A label is reachable from the file or the macro it is written in, and from
nowhere else. The original says it plainly: "SCRIPT/VS can only branch to a
label within the same input file or macro. When a new file is imbedded or
appended, a new set of labels is in effect while that file is being
processed."

So an imbedded file cannot branch back into the file that imbedded it, a macro
cannot branch to a label in the document that called it, and a footnote's loop
is its own: "Footnotes can contain labels and .GO [Goto] control words for
iterative processing ... The label must be contained within the footnote."

This implementation keeps that scope, and the reason is not deference. A
branch that could leave the unit it was written in would be a branch into a
file whose own processing state -- its position, its imbed depth, the
environment it was entered with -- belongs to another frame of the input
stack. The original's rule is the only one that leaves the stack meaning
something.

## 3. Duplicate labels: two rules, and both are kept

In a file, every label must be unique, and the original issues an error
message when two identical labels are found in the same file. In a macro,
"multiple labels with the same name are allowed ... but when SCRIPT/VS is
searching for labels in a macro, it finds only the first occurrence of the
label."

Both are kept. The macro rule looks like an accident of a sequential search,
and this implementation does not search sequentially (section 5), but a macro
that holds two labels of a name is a macro whose author may have meant either
of two things, and the original's answer -- the first one -- is the one its
documents were written against. Taking the chance to "improve" it would change
what a working macro does, which is the test framework.md section 8 rule 16
applies to capacity and this document applies to behavior.

## 4. Branching

```
.GO [TO] label
```

`TO` is accepted and ignored. Its only purpose is to allow the alternative
forms `.GOTO` and `.GO TO`; the Reference recommends the short form for
performance, which is advice about the original's parser and not about this
one.

The line before the `.GO` and the line at the label "are processed as though
they were two sequential lines from the SCRIPT file": a branch is a change of
position and nothing else -- no environment is saved, nothing is pushed, no
state is reset.

If the label is not defined in the current file or macro, the original issues
an error message and processing terminates. This implementation also stops,
and what it adds is in the message: the label as written, the file or macro
that the `.GO` is in, and the line it is on. "Label not found" alone tells an
author nothing about which of three nested macros was looking.

More than one `.GO` may name the same label, and `.GO` is most useful as the
object of an `.IF`, which is how every loop in the Reference's own examples is
written.

One ambiguity is worth naming because it is not a matter of length: a label
named TO. `.GO TO` is then both "branch to the label TO" and "branch to,
label missing". The original's syntax makes `TO` the optional keyword, so the
keyword wins and the label TO cannot be reached by the two-word form;
`.GOTO TO` reaches it. This implementation reads it the same way.

## 5. Where this implementation differs

**The eight-character label limit is not inherited.** The original says a
label "can be up to 8 characters long"; nothing depends on the number. A label
is introduced by `...` and named by `.GO`, and in both places it ends at a
blank, so a longer label cannot make an existing line mean something it did
not mean before -- which is exactly the test that kept the ten-character limit
on macro names (design.md section 2.5). A label here is as long as it is
written.

**A label is characters.** The original's are EBCDIC; a label here may be
written in any script, like a macro's name and a macro's lines.

**Labels are found by index, not by search.** The original searches, and says
so at length: `.GO` "can be relatively inefficient in files", a forward branch
is cheapest when the label is near, a backward branch when the label is near
the top, and a loop is better moved into a macro. Here a macro's labels are
known when the macro is defined, and a file's are remembered as the file is
read, so a backward branch costs nothing to find. A forward branch still has
to read ahead to find a label the file has not reached, as the original does,
but it keeps what it passes. None of this changes behavior; it means the
Reference's advice to restructure a document for the sake of label placement
is not advice a document needs here.

**The unformatted listing still omits what a branch skipped.** "Input lines
that are bypassed because of a .GO [Goto] control word ... are not shown in
the unformatted listing": the listing shows what was processed, and a line
that was branched over was not processed. That is a property of the listing,
not of the branch, and it is kept.

## 6. What is not settled here

Named so that nobody takes the silence for a ruling.

1. Whether a label is case-sensitive. The Reference's examples are lowercase
   (`...loop`, `.go loop`) and its prose is uppercase (`... HERE`), and
   neither manual says whether the two are the same label. The question is the
   one [document-processor.md](document-processor.md) answers for symbols by
   namespace, and it cannot be answered by looking at EBCDIC input where the
   case of a line is the terminal's. It waits on a document that proves it.
2. Which characters a label may hold. The Reference gives a length and no
   character rule. This document refuses a blank, which the syntax requires,
   and nothing else -- the same refusal, and for the same reason, as a macro
   name in macros.md section 7.
3. What `.EF CLOSE` has to do with it. Both control words carry the same
   change-barred remark: looping with labels inside an imbed file "may require
   an .EF CLOSE [End of File] control word at the end of the imbed file in
   order to explicitly close it". Which cases require it, and what is left
   open without it, belongs to `.EF` and to the input stack, and is specified
   with them.
