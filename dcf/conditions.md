# Conditions: `.IF`, `.AN`, `.OR`, `.TH`, `.EL`, and `.CS`

What a comparison compares, what "the most recent comparison" is and how long
it lasts, and what orders two values that are not equal.

Drafted by Claude (Opus 5) for the zOS-clones project, 30 December 2026, as the
part of the program's step 1
([document-processor.md](document-processor.md) section 7) that its own list
of families names "conditions and branching": `.GO` is specified in
[labels.md](labels.md), and this document is the rest of that family, which
labels.md leans on when it says that `.GO` "is most useful as the object of an
`.IF`".

Grounded in one manual, read for this document on 30 December 2026: the
*SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0, the level this
project targets) -- `.AN [And]` at page 66, `.CS [Conditional Section]` at
page 105, `.EL [Else]` at page 164, `.IF [If]` at page 203, `.OR [Or]` at page
274 and `.TH [Then]` at page 395 -- from the extracted text in the manuals
catalogue (`%LOCALAPPDATA%\manuals\z_OS_V3R2.text\`). Where this document says
"the original", that is what it means.

## 1. The shape of a condition

```
.IF comparand1 test comparand2 [target]
.AN comparand1 test comparand2 target
.OR comparand1 test comparand2 target
.TH target
.EL target
```

A `test` is one of six, each with its symbolic forms: `eq` `=`, `ne` `¬=` `<>`,
`gt` `>`, `lt` `<`, `ge` `>=`, `le` `<=`.

A `target` is an input line in its own right -- a control word, a macro call or
text -- and the first nonblank character after the comparison is its first
position. Where the condition holds, the target is processed next; where it
does not, the target is dropped and reading continues with the following line.
That is the same rule as a label's trailing line (labels.md section 1), and it
is why a condition can carry any line at all, including another condition.

`.IF` may be written without a target, and then it only sets the condition for
the `.TH` and `.EL` lines that follow. `.AN` and `.OR` take a target in the
original's syntax, and this implementation requires one, naming the line that
is missing it.

**Nothing here causes a break.** The target may, if it is processed, and that
is the only break in the family. `.TH` and `.EL` do not change the stored
result either; a target that is itself a comparison does.

### 1.1 `.THEN` and `.ELSE`

`.TH` may be written `.THEN` and `.EL` may be written `.ELSE`, with no blank
before the added letters. The original recommends the short forms "for
performance reasons", which is advice about its own scanner and is not
repeated here: the long and short forms cost the same in this implementation,
and a document may use whichever reads better.

## 2. The most recent comparison

`.AN` and `.OR` combine their own test with **the result of the most recently
performed `.IF`, `.AN` or `.OR`**, by `and` and by `or`. `.TH` runs its target
when that result is true, `.EL` when it is false, and any number of `.TH` and
`.EL` lines may follow one comparison: the true ones all run, or the false
ones all run.

So the stored thing is a single result, not a stack and not a nesting. A
second `.IF` replaces it. This implementation keeps it where the original's
"active environment" keeps it -- in the formatting environment of local state
([design.md](design.md) section 1.2.3) -- so `.SA` and `.RE` save and restore
it with everything else there, and a pass begins with no result at all.

**With no comparison performed, `.TH` runs its target and `.EL` does not.**
The original states the two separately and they are not symmetrical; both are
kept as they are. A document that reaches a bare `.EL` first gets silence, and
one that reaches a bare `.TH` first gets its target, which reads oddly and is
what the original does.

## 3. What is compared

A comparison is between two strings. Either may be the value of a symbol, and
**symbols in the comparands are resolved before the comparison even when
substitution is off**.

**The shorter comparand is padded with blanks to the length of the longer.**
So `ab` and `ab ` are equal, and a trailing blank never distinguishes two
values. This implementation keeps that, because it is visible to any document
that sets a symbol from a fixed-width field.

**A comparand holding a blank must be put in a symbol**, since a blank is what
separates the fields of the control word, and the original adds that such a
comparison wants substitution off so that the test and the target can still be
found. Both are properties of the line's syntax, not of the comparison, and
both hold here.

**The null-comparand idiom is a document's business, not the program's.** The
Reference teaches `.if X&answer eq Xyes` so that a null symbol cannot shift
the fields along. This implementation changes nothing that would make the
idiom unnecessary -- a null symbol still disappears before the line is
divided -- because a document that was written with the Xs must not mean
something else here.

### 3.1 The order, where the two are not equal

This is the decision the family turns on, and it is ours to make.

The original compares EBCDIC. In EBCDIC the digits are above the letters and
the lowercase letters below the uppercase; in Unicode they are the other way
about. So `.if a gt A` and `.if 9 gt z` have answers in the original that a
code-point comparison reverses.

**This implementation compares by code point**, on the characters, and says so
rather than hiding it:

1. A value here is characters (design.md section 2.4), and the comparands are
   values. An EBCDIC order would have to be invented for every character
   EBCDIC has no place for -- every Hebrew letter in a document this project
   exists to support -- so it is not an order at all beyond the original's
   repertoire.
2. A collating order from the user's locale would make the same document give
   different answers on different machines, which a document processor must
   not do.
3. Equality, the test almost every document uses, is unaffected: two strings
   of the same characters are equal in either order.

**Where it changes an answer**, it changes it for a document that compares
across the classes -- a letter with a digit, or two letters of different case.
That is the whole of the change, and it is written here and in the inventory
entry rather than left to be discovered: this is not a capacity limit, so
design.md section 2.5 is not where it belongs, but it is the same obligation
-- a reimplementation that alters what existing input means owes the reader
the case for it.

A document that wants the original's answer can have it by comparing within
one class, which is what the Reference's own examples do: the manual makes
four ordering comparisons in all -- `.if &H ge 12`, `.if &i le 1`,
`.if &*i gt &*...` and `.if &*i le &SYSMONTH` -- and every one of them
compares a symbol holding a number against a number or against another such
symbol. Its `eq` and `ne` examples compare anything at all, and the order
does not reach them.

### 3.2 `SYSPAGE` and `SYSOUT`

Two comparands are not strings. `SYSPAGE` tests the page being processed for
`EVEN` or `ODD`; `SYSOUT` tests what the output is being formatted for. Both
must be written in uppercase -- `syspage` is a string -- and both take any of
the six tests, so `SYSPAGE eq EVEN` and `SYSPAGE ne ODD` are one condition
written two ways.

`SYSOUT`'s four values are the original's device classes: `PRINT` (a 1403 or a
3800), `TERM` (a 2741 or a 3270), `PAGE` (a page printer) and `PS` (a
PostScript device). **The class a device falls in is the device description's
answer, not a table of IBM model numbers**
([device-description.md](device-description.md)): a description says what kind
of device it describes, and `SYSOUT` reports that. The Reference itself points
a document wanting more detail at `&$LDEV` and `&$PDEV`, which are system
symbols and belong to their components (design.md section 1.2.5).

## 4. `.CS`: a conditional section

```
.CS n ON | OFF | INCLUDE | IGNORE
```

`n` is a section code, 1 to 9. `ON` opens a section with that code and `OFF`
closes it; `INCLUDE` and `IGNORE` say whether the lines between them are
processed. Every code is `INCLUDE` until something says otherwise, a code may
be used for as many separate stretches as a document likes, and `.CS` causes
no break -- a section may open and close inside a sentence.

The codes live in the formatting environment with the rest of the active
environment, as the original's own note says, so they are saved and restored
with it.

**The nine codes are not inherited as nine.** Nothing in a document depends on
the number: a document that uses codes 1 to 9 is unaffected by there being
more, and a tenth code is a document this implementation can format and the
original cannot. The limit was a decimal digit in the syntax, and it stays
only in that a code must be written where the original wrote one. design.md
section 2.5 carries the row.

## 5. What is not settled here

Named so that nobody takes the silence for a ruling.

1. Whether a `.CS` code may be named rather than numbered. Dropping the
   nine-code limit makes a numbered code arbitrary rather than a digit, and a
   name would read better in a long document; but a name is a new form, not a
   relaxed one, and this project does not add forms before a library asks for
   one.
2. What `SYSOUT` answers for a device whose description fits more than one of
   the four classes, or none. The original's four are IBM hardware classes
   and a description here can be written for something that is neither a
   terminal nor a page printer. It wants the first device descriptions that
   are not the original's.
3. Whether the 255-character comparand limit is worth keeping as a diagnostic.
   It is not kept as a limit (design.md section 2.5): nothing in a document
   depends on it, and a longer comparand is a comparison this implementation
   can make. Whether a document that compares two very long strings has
   written something it meant to is a question for `trace`, and the trace work
   is not done.
