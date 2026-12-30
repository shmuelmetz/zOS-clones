# `Lines`: the requirements

The shared **line sequence**: ordered lines with physical positions, and
insert, delete, replace and append over them. It is the one part the editors'
workspace and DCF's are agreed to share.

## Whose decisions these are

Shmuel's, in three rulings:

> Operations on lines [are] needed for workspaces but they need not be [in
> the] simulated pds

(28 December 2026.) Line operations belong to a workspace, not to the
simulated PDS, which hands over a member's octets and takes new octets back.
`framework.md` section 4.2 records this.

> workspace needed for both ispf and wylbur, but still need space management
> for added/deleted/replaced members

(28 December 2026.) The editors share one workspace; the library's own space
management is separate work and is not relieved by it.

> the workspace is the heart and soul of the design

(29 December 2026, of DCF.) That made DCF's workspace a thing to design
rather than a thing to compare, and the comparison -- `dcf/design.md` section
1.7 -- found no shared abstraction but one: the line sequence. So the shared
package is `Lines` and not `Workspace`.

## What this package is, and what it is not

`dcf/design.md` section 1.7 leaves one question open: **whether `Lines` is one
package or two**, a sequence and an editing history over it. "The editors
decide that; DCF uses the sequence either way." This package is the sequence,
which is settled whichever way that question goes. It holds:

* ordered lines, each its own text, addressed by **physical position** -- the
  ordinal of the line in the sequence, 1 for the first, which changes when a
  line is inserted or deleted ahead of it;
* insert, delete, replace, append;
* what a caller must know to use those: how many lines there are, the text of
  one, and whether a position exists.

It does **not** hold:

* an editing history -- undo, redo, a change log. That is the open question's
  other half, and the editors answer it. Nothing here forecloses it: a history
  over this sequence can record what it was told to do, because every
  operation names a position and carries its own text.
* **sequence numbers.** `dcf/design.md` section 1.7: "Sequence numbers are not
  part of what they share." In DCF a sequence number identifies the referent
  of a message and nothing orders, finds or writes a line by one; in an editor
  it is a position, a key and the thing written back. A caller that keeps
  numbers keeps them -- `Sources.Line_Number` is the type for them, and
  `Sources.Line_Stores` already holds a member's lines with their numbers and
  modification levels as READ. This package is about editing order, which is
  a different datum from a recorded number, as a physical line is a different
  datum from the number written in its columns (`sources.ads`,
  `Physical_Line`).
* renumbering. It needs a numbering, which this package does not have.
* a file, a member, a record format or a code page. Lines in, lines out: what
  a line's octets mean is the code page service's, and what a record is is
  `Record_IO`'s.

## What the operations must do

1. **Positions are the sequence's own, and they move.** Inserting before line
   3 makes the old line 3 into line 4. A caller holding 3 now names a
   different line, which is what a physical position is; a caller that needs
   an identity that survives an insert needs a key, and a key is a numbering.
2. **A position that does not exist is refused, naming it and the count.**
   Not clamped, not appended to the end, not ignored: a caller asking for line
   10 of a sequence of four has a bug, and silently editing line 4 hides it.
   Appending is its own operation, so nothing needs the clamp.
3. **Insert before, append after.** `Insert (S, Before => N, Text)` puts a
   line where N was, so inserting before 1 puts a line at the front and
   inserting before Count + 1 is the same line as appending. Both are allowed
   because both read naturally at a call site.
4. **A failed operation changes nothing** (framework.md section 8, rule 0e).
   A refused insert leaves the sequence as it was, count and all.
5. **Delete takes one line or a range**, and a range is refused whole where
   either end does not exist: deleting 3 .. 10 of a sequence of four deletes
   nothing.
6. **Replace changes the text of a line and nothing else**, including the
   count.
7. **An empty sequence is a sequence**, not an error: a workspace starts
   empty, and appending to it is the ordinary first operation.
8. **A line's text is its own.** The sequence copies what it is given and
   hands back a copy; a caller that frees or overwrites its own buffer does
   not change what the sequence holds.
9. **A line that goes out is freed.** `Sources.Line_Stores` does not free, and
   is right not to: a source is read once and then only asked about. A
   sequence is edited, and a session may replace the same line a thousand
   times, so what it drops goes back. This does not constrain the editing
   history that may yet be written over it: a history records what it was told
   to do, text and all, rather than holding the sequence's own pointers --
   pointers it could not hold across a `Clear` either.

## What it is for

Two callers, ready now, which is more than the rule asks of a shared package
(framework.md section 4.1, "a shared package may be written with one caller
ready; the mantra is plan ahead"):

* the **editors' workspace** (ISPF, Wylbur) is built on one, and its prefix
  commands, its line commands and its undo act on it;
* **DCF** uses one for each working file's sequences (`dcf/design.md` section
  1.5) and for a source read from a sequence rather than from a library.

## Tests

The suite is Ada and calls the package (framework.md section 8, rule 13).
There is no command here to drive: a line sequence is not something a user
runs, and a test that went through one would be testing an argument list.
