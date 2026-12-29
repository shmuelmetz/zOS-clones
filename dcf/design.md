# DCF: the design

What the document processor is made of: the workspace that holds a run, the
parts outside it, and the interfaces between them. Readers are whoever
implements DCF or reviews an implementation.

This is not a specification. The specifications --
[document-processor.md](document-processor.md),
[script-command.md](script-command.md),
[device-description.md](device-description.md) -- state what can be observed
from outside the program and nothing else, and they are what a conforming
implementation must meet. This document says how **this** implementation
meets them, and may be replaced wholesale by a design that meets them
otherwise. Every constraint it cites is cited from a specification; no
specification cites this document back, so that the specifications stay
implementable by someone who has not read it (framework.md section 8.2, and
rule 6 on what a session that writes code is given).

Drafted by Claude (Opus 5) for the zOS-clones project, 29 December 2026, at
Shmuel's "the specs give black box constraints; they are not and should not be
design" and "the workspace is the heart and soul of the design". The design
material that had been written into the two command specifications is here
instead; what is left there is constraint.

## 1. The workspace

### 1.1 What it is

The **workspace** is the whole of the state of one formatting run: everything
the program knows between reading an input line and writing a page. One run
has one workspace, created when the run starts and discarded when it ends, and
a pass is a transformation of it.

It is the centre of the design (Shmuel, 29 December 2026: "the workspace is the
heart and soul of the design"), and the reason is that nearly every question
these specifications leave hard is a question about the workspace rather than
about the formatter:

  * **What a pass is** -- a pass reads the document from the start, so what a
    second pass knows that the first did not is exactly what the workspace
    carries across a pass boundary, and nothing else (section 1.3).
  * **What settling means** -- `passes=settle` (script-command.md section 3)
    is decidable only because it is a statement about one named part of the
    workspace: a pass that changed no value in the reference table has settled
    (section 1.4).
  * **Where a side effect happens** -- the rule that a side effect happens
    once is enforceable only if there is one place that records what has been
    met and what has been performed (section 1.5).
  * **How `.WF` can be read back** -- the original's own advice is to imbed
    what `.WF` wrote, in the same document. That is coherent when the writing
    goes into the workspace and the file is what is left of it (section 1.5).
  * **Whether two documents can be formatted at once** -- they can, because
    the state of a run is one object and not a set of package variables
    (section 1.6).
  * **Why the hard part is not the passes** -- the state that crosses a pass
    boundary is a short list and a table settles it (section 1.3). The state
    that nests within a pass, saved and restored at nine kinds of construct
    with two tables and two ways of addressing a save, is where the work is
    (section 1.2.2).
  * **What a test compares** -- a test that compares rendered text compares
    line breaking, which the specification does not promise
    (document-processor.md section 6). A test that compares workspaces
    compares what the program decided.

### 1.2 Two areas: global state and local state

The workspace covers two areas, and they behave so differently that treating
them as one list of parts hides the whole difficulty (Shmuel, 29 December
2026: "workspace covers two areas: local state, relevant to, e.g.,
hyphenation; global state, carried over between passes. Of these, the local
state is more complicated").

**Global state** is reached by name, there is one of each, and it is changed
in place. A macro defined inside a keep is still defined after the keep; a
message logged on pass one is still logged on pass three. Some of it crosses a
pass boundary and some does not (section 1.3), but none of it nests.

**Local state** is the **formatting environment**: the settings in force at a
point in the document. It nests, it is copied and discarded rather than
changed back, and the original gives it two tables, a stack, names, and a
documented hazard. Section 1.2.2 is about nothing else.

#### 1.2.1 Global state

| Part | What it holds |
|---|---|
| `Symbols` | user symbols, from `.SE` and `.DV`, and the system symbols, `&$PASS` and `&$PSNO` among them |
| `Definitions` | macros and the tags that are macros (document-processor.md section 4) |
| `File_Ids` | the bindings in force, as `.DD` has left them, over the bindings the caller gave (script-command.md section 2.2) |
| `Input` | the stack of open sources, each with its source, line and open tag |
| `Written` | the lines `.WF` has written, one sequence per bound file-id (section 1.5) |
| `Model` | the document units and the tag record (document-processor.md, "Retaining tags") |
| `References` | the value each forward reference was last seen to have, and whether any changed this pass |
| `Performed` | the side effects met, and which have been performed, with the source and line of each |
| `Messages` | the message log and the counts by severity |

`Input` is a stack, but it is global state all the same: an imbed does not
save the settings, and what is pushed is a place being read, not a copy of
anything.

#### 1.2.2 Local state: the formatting environment

The original names it, divides it and says how it is saved: "The `.SA` [Save
Environment] and `.RE` [Restore Environment] control words save and restore a
copy of the active and page environments along with the `.TI` [Translate
Input] and `.TR` [Translate Character] translate tables. Only a copy of the
active environment is saved at the beginning of a keep (except inline keep),
float, running heading, running footing, footnote leader, footnote, table, and
named area." Its Table 25 lists the **active** environment -- the current font,
indentation, line spacing, formatting mode, centering, column definition,
tabs, underscoring, hyphenation settings, the font save stack and a dozen more
-- and Table 26 the **page** environment -- margins, page length and width, line
length, page numbering, hyphenation on or off, and the hyphenation limits
`MINPT`, `MAXPT`, `MINWORD` and `LADDER`.

Four things about it are why it is the more complicated half, and all four are
the original's, not ours:

1. **There are two environments, not one, and they are saved by different
   events.** `.SA` saves both; a keep, a float, a running head or foot, a
   footnote, a table or a named area saves only the active one. So they cannot
   be one record with one save operation.
2. **Saves are addressed two ways.** `.SA` builds a last-in-first-out stack
   *and* a named save space -- `envname`, up to 16 characters -- and `.RE`
   with no name restores the most recent unnamed save while `.RE envname`
   restores that one. With no save active, `.RE` restores the **initial**
   environment, so the initial settings are always the floor, and several of
   them come from the logical output device (device-description.md), which is
   how a device reaches the formatting at all.
3. **A sub-environment copies in and does not copy back.** The original's
   Table 9 says the fields carried into a running heading or footing are
   "not carried back to the normal text environment". So the operation is copy,
   use, discard -- never a reference to the enclosing environment, which would
   let a running head change the text that follows it.
4. **Some of what is saved is a count, not a setting.** The original saves
   "the number of lines remaining" for centering and for symbol substitution,
   and `LADDER` is a limit on consecutive hyphenated lines. Saving and
   restoring a count is a behaviour: a footnote's own lines do not count
   against the ladder of the text it hangs from.

**Hyphenation is the case that shows why this is hard**, and it is why he
named it. To hyphenate one word the formatter needs the hyphenation settings,
which are in the active environment; the limits and whether hyphenation is on
at all, which are in the page environment; the ladder count, which belongs to
the output rather than to either; the line length and the current font, to
know whether the word fits; and the language of the span, which is the text's
(section 2). Five pieces of state with four different lifetimes, for one
decision taken thousands of times in a document.

##### What is composed is not part of the environment

The original's own caveat: "When the environment is saved with the `.SA`
control word, many formatting values are also saved for the current line being
built. If these values are restored while another line is being built,
SCRIPT/VS might give unexpected results", with the advice to put a `.BR`
before the `.SA` and before the `.RE`.

Here the state of what is being composed -- the line being filled, the
vertical position, the column, the keep or footnote open -- is **not** part of
a saved environment. It is its own part, `Composition`, and `.SA` and `.RE`
do not touch it. The hazard then cannot arise, the original's advice stays
good because a `.BR` is still a `.BR`, and nothing is lost: "might give
unexpected results" is not behaviour a document can rely on, and where
fidelity would cost correctness, correctness wins (framework.md, the fidelity
rule).

`Composition` is also not the page, which is why it is not called that: a
footnote, a float or a named area is composed outside the page's flow and has
composition state of its own while the page's waits.

What `.RE` does keep from the original is that restoring is **not** a silent
assignment: if the column definition or the formatting mode changes as a
result, a break occurs, exactly as if the change had been written out. That is
observable, so it is in the specification and not only here.

| Part | What it holds |
|---|---|
| `Active` | the active environment of Table 25, one record, copied on save |
| `Page_Environment` | the page environment of Table 26 |
| `Translations` | the `.TI` and `.TR` tables, saved with both |
| `Saves` | the stack of unnamed saves and the named ones, each holding what the saving event saves |
| `Composition` | the line being filled, the vertical position, the column, and each open keep, float, footnote or named area with its own |

The word "environment" is used for two things in this project and both keep
it, because the original's is user-visible in `.SA` and `.RE`: the
**formatting** environment is this section, and the caller's `Environment`
(section 3) is the library chains and the message sink. Neither is ever
written without its qualifier where both could be meant.

#### 1.2.3 What is not in the workspace

`Settings` and `Environment` are
bound before the run and are read-only while it lasts (script-command.md
section 5), so a document cannot move the output by setting a symbol; the
library chains, the devices and the renderers are the environment's, since
they are the same for every pass and for every run that shares the
environment. The boundary is the point: the workspace is what a document can
change, and everything a document cannot change is outside it.

### 1.3 What crosses a pass boundary

A pass reads the document from the beginning, so a part that the document
rebuilds as it is read must start each pass empty -- otherwise the second pass
begins in a state the first pass ended in, which no document was written to
expect.

**All of the local state goes**, and that is the simple half: a pass begins in
the initial formatting environment, with the save stack and the named saves
empty and nothing composed. The initial settings come from the logical output
device and the profile, both of which are the same on every pass, so a pass
begins where the first one began.

The global state divides:

| Part | At a pass boundary |
|---|---|
| `Symbols` | emptied; the system symbols set afresh from the pass about to run |
| `Definitions` | emptied |
| `File_Ids` | back to the bindings the caller gave |
| `Input` | emptied, and the primary input pushed |
| `Written` | emptied (section 1.5) |
| `Model` | discarded, except the writing pass's, which is what the renderer is given |
| `References` | **kept**: the values learned, and the flag saying whether this pass changed one |
| `Performed` | kept, because what was met on an earlier pass is reportable |
| `Messages` | kept, because a warning on pass one is still a warning |

`References` is the only part whose **values** a later pass reads, which is
what a pass handing on what it learned comes to. `Performed` and `Messages`
are kept for the report, and no formatting decision reads them.

So "global" and "crosses a pass boundary" are not the same property, and the
difference is worth keeping straight: `Symbols` is global within a pass and
emptied between passes, because the document sets its symbols again as it is
read again. What crosses is only what a pass **learned** rather than what the
document **said**.

A non-writing pass lays out pages in full. It must: a forward reference to a
page number has no value until the page has been laid out, so the work is the
same and only the writing is withheld.

### 1.4 Settling

`passes=settle` repeats passes until one changes nothing, then runs one more,
which writes. "Changes nothing" is `References` reporting that no value moved
during the pass. The limit, `passes-limit=`, is a count of passes and not of
anything in the workspace.

When the limit is reached, the message names the reference that oscillated,
which `References` can say because it records the value a reference had and
the value it has.

### 1.5 `.WF`, and reading back what it wrote

`.WF` writes lines to a file-id -- `DSMUTWTF` by default, another where `.DD`
has bound one -- and the original's own guidance is to imbed what was written,
in the same document (SH35-0070-07, `.DD` remarks: "use DSMUTWTF and .WF IMBED
to imbed any member that is written by .WF any time in the document"), with
`.WF IMBED` a parameter of the control word for exactly that. So reading back
is not an edge case to be tolerated; it is what the facility is for.

The design makes writing a workspace operation:

1. `.WF` appends to the `Written` sequence for the file-id it is bound to.
   This happens on **every pass**, as the control word is met.
2. `.WF IMBED` pushes that sequence on `Input`. What is read back is what this
   pass has written so far, which is the only answer that does not depend on
   the pass count.
3. `.WF ERASE` empties the sequence.
4. `Written` is emptied at each pass boundary, so the sequence a pass reads
   back is its own.
5. The **file** is written once, from the sequence left at the end of the
   writing pass. Whether that appends to what the file held or replaces it is
   the specification's business (script-command.md section 2.3), not the
   workspace's: the workspace hands over a sequence of lines.

This is what the rule "a side effect happens once, on the writing pass"
(script-command.md section 3) comes to for `.WF`: the write into the workspace
is not a side effect at all, since nothing outside the run can see it, and the
one thing that is -- the file -- happens once.

Two consequences follow, and both are stated in the specification because a
document can observe them:

  * A sequence that `Input` is reading may not be written, which is the
    original's rule that `.WF` cannot write a file in use for `.AP` or `.IM`,
    and that an `.EF` without `CLOSE` leaves it in use. The check is against
    the input stack, and the refusal names the file-id and the line that
    opened it.
  * `.SY` is performed when the **writing** pass meets it, and not at all if
    the writing pass does not meet it. An earlier pass that met it records it
    in `Performed`, and that record is diagnostic only. The alternative --
    performing on the writing pass what an earlier pass met -- would run a
    command the document deliberately skipped, since a document may branch on
    `&$PASS`. This also settles what `trace=io` reports: `Performed` holds
    both the meeting and the performance, so it reports both, which
    script-command.md section 10 guessed at and could not settle without this.

### 1.6 What the workspace is not

  * **Not a set of package variables.** `Workspace` is a type with state,
    created per run. Two documents formatted at once, an editor with two
    windows and a test suite running cases in sequence are the same
    requirement, and nothing in the program reaches a part of a workspace
    except through the workspace it was given.
  * **Not copied.** The type is limited: copying one would duplicate open
    sources and a half-laid-out page, and there is no use for the copy.
  * **Not saved.** There is no resume-from-pass-three. A saved workspace is a
    second format to keep in step with the program, and the one part worth
    saving, `References`, is small and is recomputed by running the passes.
    `--show-workspace` prints it for diagnosis; nothing reads that back.
  * **Not the editors' workspace** (section 1.7).

### 1.7 The comparison framework.md section 4.2 asked for

Section 4.2 settled that ISPF and Wylbur share one workspace and left open
whether DCF joins them. It does not, and the comparison says why:

| | the editors' workspace | DCF's |
|---|---|---|
| what it holds | the lines being edited | the state of a formatting |
| its unit | a line, at a position | a page being laid out, a symbol, a macro, a reference |
| what changes it | the user, a command at a time | the document, an input line at a time |
| history | undo, and sequence numbers to write back | none: a pass is repeated from the source, not undone |
| lifetime | the editing session | one run, most of it reset per pass |
| saved | yes, to a member | never (section 1.6) |

There is no abstraction over those two columns that is not an empty word.

What they **do** share is one part: a **line sequence** -- ordered lines with
physical positions, and insert, delete, replace and append over them. The
editors' workspace is built on one; DCF uses one for each `Written` sequence
(section 1.5) and for any source read from one rather than from a library. So
the shared package is `Lines`, not `Workspace`, and framework.md section 4.2's
ruling that line operations belong to a workspace and not to the simulated PDS
is where it already puts the structure.

`Lines` has two callers ready, which is more than the rule asks ("a shared
package may be written with one caller ready; the mantra is plan ahead",
framework.md section 4.1), so it is written as a package from the start and
not cut out of the editors later.

### 1.8 The interface

    type Workspace is limited private;              --  Dcf.Workspace

    procedure Open  (W : out Workspace;
                     Of_Run : Settings; Within : Environment);
    procedure Begin_Pass (W : in out Workspace;
                          Number : Pass_Number; Writing : Boolean);
    procedure End_Pass   (W : in out Workspace);
    function  Settled    (W : Workspace) return Boolean;
    function  Outcome_Of (W : Workspace) return Outcome;

    --  global state (section 1.2.1)
    function Symbols     (W : aliased in out Workspace) return Symbols_Ref;
    function Definitions (W : aliased in out Workspace) return Definitions_Ref;
    function File_Ids    (W : aliased in out Workspace) return File_Ids_Ref;
    function Input       (W : aliased in out Workspace) return Input_Ref;
    function Written     (W : aliased in out Workspace) return Written_Ref;
    function Model       (W : aliased in out Workspace) return Model_Ref;
    function References  (W : aliased in out Workspace) return References_Ref;
    function Performed   (W : aliased in out Workspace) return Performed_Ref;
    function Messages    (W : aliased in out Workspace) return Messages_Ref;

    --  local state (section 1.2.2)
    function Active      (W : aliased in out Workspace) return Active_Ref;
    function Page_Env    (W : aliased in out Workspace) return Page_Env_Ref;
    function Translations(W : aliased in out Workspace) return Translations_Ref;
    function Composition (W : aliased in out Workspace) return Composition_Ref;

    type Saved_Part is (Active_Only, Active_And_Page);
    procedure Save    (W : in out Workspace; What : Saved_Part;
                       Named : String := "");
    procedure Restore (W : in out Workspace; Named : String := "";
                       Broke : out Boolean);
    procedure Restore_Initial (W : in out Workspace);

The parts are reached through the workspace and are never passed around on
their own. A control word needs several of them at once -- `.SE` needs
`Symbols` and `Messages`, `.IM` needs `File_Ids`, `Input` and `Messages` --
and a procedure that takes five parts is the shape in which parts start being
reached some other way.

`Save` and `Restore` are the whole of section 1.2.2's mechanism, in one place
rather than in each construct that saves. `What` is why: a keep, a float, a
running head or foot, a footnote, a table and a named area pass `Active_Only`
and `.SA` passes `Active_And_Page`, so the difference between them is an
argument at one call and not a second code path. `Named` empty means the
unnamed stack. `Broke` tells the caller that restoring changed the column
definition or the formatting mode and so caused a break, which the caller must
know because the break is in its output, not in the workspace's.

`Restore_Initial` is `.RE` with nothing saved, and the floor of the stack.

`Begin_Pass` does the emptying of section 1.3, so that the table above is one
procedure and not a rule each part remembers for itself. `Settled` asks
`References`. `Outcome_Of` builds what script-command.md section 8 gives a
caller that is not a shell.

## 2. Text: Unicode and direction

Every structure that holds text holds it the same way, and the way is settled
here rather than in each part, because a part that holds text otherwise
cannot be repaired by the part that reads it (Shmuel, 29 December 2026: "the
data structures must accommodate bidi and Unicode").

### 2.1 What a run of text is

A **run** is a sequence of Unicode characters in **logical order** -- the order
in which they are read aloud -- together with the attributes that are constant
over it: its base direction, and its script and language where they are known.
A paragraph is a sequence of runs. Nothing anywhere holds text in visual
order, and nothing holds text as octets.

Logical order is not a preference. The thrust of the work is mapping existing
documents to PDF, text and markup languages (document-processor.md section 1),
and of those, DocBook and Markdown have no notion of visual order at all:
they carry characters and let a reader lay them out. A model in visual order
could produce none of them, and could not re-break a paragraph to a second
width either.

Octets exist at exactly two places, both of them boundaries: input, where the
code page service turns a member's octets into characters, and output, where a
renderer that writes octets turns characters back. In between there are
characters. A character with no mapping on the way out is reported, naming the
character, the member and the position, and is never replaced by anything
(codepage/README.md: no default page, no substitution).

### 2.2 Direction

**DCF has no bidirectional facility**: SH35-0070-07 does not use the word, and
its only "Arabic" is a style of page number. **Waterloo SCRIPT has one**,
designed by Shmuel Metz in 1975-76, and this implementation accepts its
control words -- `.TD` text direction, `.JD` justify direction, `.ID` input
direction, `.DR` output direction (document-processor.md section 2). So the
facility is not ours to invent; what is ours is holding direction in the
structures rather than in the text, and getting from four control words to
Unicode without losing a document that uses them.

Two consequences shape the structures. A document written for DCF alone says
nothing about direction, so there must be a base direction for it to inherit.
A document written for Waterloo SCRIPT says a great deal, including `.ID`,
which declares that its **input** is in visual order -- so visual order is
read, at exactly one place, and converted to logical order as the line is
decoded. That is the only point in the program where visual order is a thing
that exists, and the `.ID` state belongs to `Input` (section 1.2) for that
reason.

  * every paragraph has a base direction, and it comes from the first of
    these that is given: the document, by `.JD` or `.TD`; the logical
    device's `direction` field (device-description.md section 2.1); `ltr`;
  * a span may override the base direction, and an override is recorded as a
    span with a direction, not as characters inserted into the text. The
    Unicode **isolate** characters are what an override means, so a document
    that contains them is read as spans; a document that contains the
    deprecated embedding and override characters is read too, and a message
    says so once;
  * the Unicode bidirectional algorithm is applied by the **renderer**, as
    late as possible, and reordering is never stored. A text renderer applies
    it and emits visual order, because a terminal has no algorithm of its own;
    a PDF renderer applies it to place glyphs; a DocBook or Markdown renderer
    does not apply it at all and records the direction instead;
  * mirroring -- a bracket that faces the other way in a right-to-left run --
    is the renderer's, from the Unicode `Bidi_Mirrored` property, and the
    model holds the character the document had;
  * `.DR` and the device's `reorder` field are the same question asked from
    the two ends: whether the device will take text out of order, or whether
    the program must hand it over already reordered. The device answers it,
    the document may override it, and a renderer that streams needs the
    answer before the first line (device-description.md section 2.1).

### 2.3 Counting

Three units, kept distinct, each with the one job it is good for:

| Unit | What it counts | Used for |
|---|---|---|
| character | Unicode characters | positions in text: a column in a message, the argument of a control word that names a character, a symbol's length |
| grapheme cluster | what a reader calls a letter | moving through text, and nothing else |
| cell | a terminal's columns, as device-description.md section 2 defines them | widths and line lengths on a `line` device |

A position reported in a message is a character position, because that is what
a user editing the source can count to. A width is in cells, because a
combining mark takes no width and a wide character takes two, and a formatter
that confused the two would break pointed Hebrew lines early by the number of
points. Octets are never a unit of either.

**A symbol's length is in characters**, which the language's own documentation
must state, since the original's is in octets and a document that computed a
width from `&L'` got a different answer. This is a change, and it is the right
way for it to change: the alternative is a length nobody can use for anything.

### 2.4 What each part must therefore hold

| Part | What the rule comes to |
|---|---|
| `Symbols` | a value is a run, not a string of octets; the length operator counts characters |
| `Definitions` | macro text is characters, so a macro may be written in any script |
| `Input` | a line arrives as characters; the line number is the source's, the column is in characters |
| `Written` | lines are held in logical order, so `.WF IMBED` reads back the text that was written and not a rendering of it |
| `Composition` | the line being filled is a sequence of runs, not an array of characters: a line may be part Hebrew and part English, and the break decision needs both |
| `Translations` | a `.TI` or `.TR` table maps characters to characters, so it is not a 256-entry array and cannot be one |
| `Model` | a unit holds runs, and carries the paragraph's base direction as an attribute of the paragraph |

Line breaking is over the characters of the paragraph by the Unicode
line-breaking algorithm, not by blanks alone, so that a script without blanks
between words can break at all; hyphenation is per span, by the span's
language, and a span whose language is not known is not hyphenated rather than
hyphenated wrongly.

## 3. The run

    source -> decode -> control words <-> tags
                              |
                       document model
                              |
             text | PDF | DocBook | Markdown

Tags and control words call each other, because in this implementation a tag
runs a macro made of control words (document-processor.md section 4). Choices
that depend on the output format stay in that format's module.

    procedure PScript;                       --  parse, run, report, exit
    package Formatter is
       function Run (Of_Run : Settings; Within : Environment) return Outcome;
    end Formatter;

`PScript` is the command: the words it was given and the exit status, and
nothing else is its business. `Formatter.Run` opens a workspace, runs the
passes, and returns the `Outcome`. An editor or the test suite calls
`Formatter.Run` and never the command.

| Owned by | What |
|---|---|
| the command | the words it was given, and the exit status |
| `Settings` | one value per option, each with the channel it came from; read-only once the run starts |
| `Environment` | the chain per role, the current library, the message sink, the devices |
| the workspace | section 1 |

## 4. The parts outside the workspace

| Abstract | Subclasses | Why abstract |
|---|---|---|
| `Name_Convention` | `Native`, `CMS_Like`, `TSO_Like` | the derivation rules are behaviour (script-command.md section 2.1) |
| `Renderer` | `Text`, `PDF`, `DocBook`, `Markdown` | one output format each |
| `Device` | `Line_Printer`, `Terminal`, `Page`, `None` | the specification's three classes of logical device, and none |
| `Message_Sink` | `Console`, `File`, `Both`, `Collecting` | the test suite needs the last |
| `Dialect` | `DCF`, `Waterloo_SCRIPT` | a dialect is the control-word language: which names are recognized and what each means. Each has a base and takes in whatever of the other does not conflict, so `.DR` defines a rule in the `dcf` dialect and sets output direction in the other (document-processor.md section 2) |
| `Source`, `Library` | `Sources`, `Libraries` | the shared packages (framework.md section 4.1) |

`Binding` -- what a file-id points at (script-command.md section 2.2) -- is a
variant type and not a class hierarchy: the three kinds are closed, and every
one of them ends in a `Source`, so one case statement is clearer than three
subclasses answering the same question.

`Library_Role` is an enumeration and the chains are an array over it, so that
adding a role is one line and no new mechanism. Every role exists from the
start, empty where nothing is bound: an empty chain gives a better diagnostic
than a role that does not exist.

`Symbols`, `Definitions`, `Input`, `Written`, `Composition`, `References`,
`Performed` and `Messages` are not classes. There is one of each per
workspace and nothing varies by kind; they are types with state.

### 4.1 A device

    type Device is tagged private;                    --  Devices.Device
    function Described (Name : String; In_Chain : …) return Device;
    function Class_Of  (D : Device) return Device_Class;
    function Measure   (D : Device; Field : Field_Name) return Measurement;
    function Fonts     (D : Device) return Font_List;
    function May_Reorder (D : Device) return Boolean;
    function Source_Of (D : Device; Field : Field_Name) return Source_Name;

`Source_Of` is in the interface and not only in a diagnostic, because
`--show-device` and the refusals of device-description.md section 4 both need
it, and a field's provenance is the one thing a user asks about a description
they did not write.

The formatter asks a `Device` for geometry and never for its name. A
`Renderer` takes the `Device` and may refuse it. That is the whole coupling,
and it runs one way.

## 5. What is not designed yet

Each is a decision that waits on work not yet done, named here so that nobody
takes the silence for a ruling.

1. How the tag record is carried: a stack per unit, or an index into one tree
   (document-processor.md). It is a question about `Model`, and the answer
   wants a renderer that reads it.
2. `Composition`'s own structure -- what a keep, a footnote awaiting placement
   and a running head are as types, and how many of them may be open at once.
   It wants the first renderer, since what is composed is what a renderer must
   be handed. The division it sits in is settled (section 1.2.2); its inside
   is not.
3. Whether `Lines` (section 1.7) is one package or two, a sequence and an
   editing history over it. The editors decide that; DCF uses the sequence
   either way.
4. Which Unicode library does the bidirectional algorithm, the line-breaking
   algorithm and the character database, and whether one library does all
   three. The structures of section 2 are what they are whichever it is, which
   is the point of settling them first; what waits is the dependency, and with
   it which version of Unicode the program reports (`version` prints it,
   script-command.md section 5).
5. Shaping -- the glyph forms a script needs, and the fonts that carry them.
   It is a renderer's question, not the model's, since the model holds
   characters; it has to be answered before the PDF renderer is written, and
   it decides nothing above it.
