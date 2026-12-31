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
    workspace: a pass in which no symbol took a new value has settled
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
    (section 1.2.3).
  * **What a test compares** -- a test that compares rendered text compares
    line breaking, which the specification does not promise
    (document-processor.md section 6). A test that compares workspaces
    compares what the program decided.

### 1.2 Three components

The workspace has three conceptual components, and they are told apart by
their dynamics rather than by what they are about (Shmuel, 29 December 2026:
"workspace has three conceptual components: invocation state, information
frozen at the time of invocation; global state, dynamic information carried
over between passes, e.g., variable values; local state, dynamic information
about, e.g., a line, a page", with "most of the heavy lifting, e.g.,
hyphenation, will be tied to the local state"):

| Component | Its dynamics |
|---|---|
| invocation state | frozen when the run is invoked, and read-only for its whole life |
| global state | dynamic, and carried over between passes |
| local state | dynamic within one pass, and rebuilt by the next |

This is the division everything else in section 1 follows from. It answers
what crosses a pass boundary (section 1.3) without a second rule, it says
where a part belongs by asking one question about it, and it puts the heavy
lifting in one place.

#### 1.2.1 Invocation state

| Part | What it holds |
|---|---|
| `Settings` | one value per option, each with the channel it came from (script-command.md section 4) |
| `Chains` | the library chain per role, in the order given (script-command.md section 2) |
| `Devices` | the logical device in force, its fields resolved and each field's provenance (device-description.md) |
| `Font_Metrics` | the metrics of every font the `fonts` chain carries, read once (section 4.2) |
| `Sink` | where messages go, settled before any other setting is interpreted (script-command.md section 6) |
| `Dialect` | which control-word language, and so what every name in the document means (document-processor.md section 2) |

**It is in the workspace, not outside it.** An earlier draft of this document
had the settings and the caller's surroundings outside, on the argument that
the workspace is "what a document can change". That drew the line in the wrong
place. Everything about one run belongs to one object: two documents formatted
at once must not need their settings paired back up with their workspaces by
whoever called, and every diagnostic wants the invocation state beside the
rest -- a message about a device field is useless without the device.

What *frozen* buys is that the line is enforced in one place: the component is
read-only for the life of the run, so no convention has to be remembered about
who may write to a setting. A document cannot move the output, because nothing
can.

What is outside the workspace is the world: the contents of the libraries, the
files, the renderer's output. Not any state of the run.

#### 1.2.2 Global state

| Part | What it holds |
|---|---|
| `Symbols` | user symbols, from `.SE` and `.DV`, **and their values from earlier passes** |
| `Definitions` | macros and the tags that are macros (document-processor.md section 4) |
| `Working_Files` | the files the run owns, by file-id: the table of contents (`DSMUTTOC`), what `.WF` writes (`DSMUTWTF`), the messages (`DSMUTMSG`), the terminal files -- `DSMTERMI`, which `.RV` and `.TE` read, and `DSMTERMO`, which `.TY` writes ([terminal.md](terminal.md)) -- and any the document defines with `.DD` |
| `File_Ids` | the bindings of those file-ids to files |
| `Dictionary` | the addenda `.DU` has added and deleted |
| `Performed` | the side effects met, and which have been performed, with the source and line of each |
| `Messages` | the message log and the counts by severity |

**"E.g., variable values" names an example, not the component.** The component
is defined by its dynamics -- dynamic, carried over between passes -- so what
belongs in it is found by asking that question of each mechanism, not by
taking the example for the list. Two more answer it:

**The working files are the other thing a pass hands on** (Shmuel, 29
December 2026: "working files explicitly created by the document are
conceptually part of the global state"), and they are also where the table of
contents lives. An earlier draft of this section invented a `Contents` part to
hold "the head-levels collected with their page numbers" -- the second time in
this document that a mechanism was invented instead of looked up. The original
has one: `DSMUTTOC`, "table of contents file", which SH35-0070-07 lists among
the internally defined file-ids a `.DD` may redefine, beside `DSMUTWTF` (the
`.WF` file), `DSMUTMSG` (the message file), `DSMTERMI` and `DSMTERMO` (the
terminal files) and `DSMUTCTF`. So a pass collects headings by writing them to
a file, and a later pass places them by reading that file, which is the same
mechanism as `.WF` and `.WF IMBED` (section 1.5) and needs no second one.

That settles the shape: the component holds **files**, named by file-id, not a
structure per kind of collected thing. A file the document creates with `.DD`
and writes with `.WF` sits in it on the same terms as the table of contents,
which is what his rule says, and the index entries need no part of their own
either.

`File_Ids` goes with them, and the manual does not settle it. SH35-0070-07
gives no remark on whether a `.DD` binding survives a pass boundary, and an
earlier draft of this document asserted that it does not, reasoning that `.DD`
is re-executed on every pass. That reasoning was mine, not the manual's. The
design settles it the other way, for a reason the manual does supply: a file
written on one pass must be found on the next, and it can only be found under
the binding it was written under, so the binding lives as long as the file
does. Where a later pass re-executes a `.DD` that binds the same file-id
elsewhere, the new binding takes effect and a message reports it, naming the
file-id and both files.

`Dictionary` is run-scoped by the original's own words: the changes `.DU`
makes "are in effect only during the formatting of the current document". Not
the current pass -- the document. So a word added on pass one is still added on
pass two, and spelling verification gives the same answer on every pass, which
it must, or a document's unverified-word count would depend on the pass count.

**Persisting variables is the whole point of a second pass, and a great deal
is built on it** (Shmuel, 29 December 2026). This is the load-bearing
statement of the component, not a detail of it: a symbol set on pass one and
read on pass two is the mechanism, and everything that needs a value from
later in the document than where it is used stands on that one fact -- a table
of contents, a list of figures, every cross-reference to a page, a total, a
"continued" heading, a count of anything the document has yet to produce.

The original says so twice. "Two formatting passes are required when a
symbolic value is needed earlier in the document than when it is set; for
example, a page number in a table of contents", and, of symbols in particular:
"The TWOPASS or FPASSES option of the SCRIPT command can result in symbols
being defined during the first pass that can be substituted during the second,
even though these symbols are defined physically later in the SCRIPT file than
when they are referenced" (SH35-0070-07, `TWOPASS` and the `.SU` remarks).

So the symbol table **is** the forward-reference mechanism. An earlier draft of
this document had a separate part holding "the value each forward reference was
last seen to have", on the reasoning that a pass re-reads the document and so
re-sets its symbols. That was an invention standing beside the real mechanism,
and it would have been written while the symbol table -- the thing documents
actually use -- was emptied at every pass boundary, which would have broken
every document that has a table of contents. The part is gone and nothing
replaces it.

The system symbols are not part of this, and not a uniform exception to it
either: section 1.2.5 takes them case by case.

`Definitions` carries over with the symbols: the original keeps definitions in
the symbol table, which is also why a definition found in a library is "moved
into the symbol table" (script-command.md section 2.4).

`Performed` and `Messages` carry over so that the report covers the whole run,
and no formatting decision reads either.

#### 1.2.3 Local state

Everything dynamic that one pass builds and the next rebuilds. His examples
are a line and a page, and the parts are in that spirit:

| Part | What it holds |
|---|---|
| `Input` | the stack of open sources, each with its source, line and open tag |
| `Model` | the document units and the tag record (document-processor.md, "Retaining tags") |
| `Counters` | the numbering that accumulates through a pass: head levels, footnotes, and whatever else is numbered in order |
| the formatting environment | the rest of this section |

**What an entity in local state may include.** Wherever a part of local state
holds a piece of the document -- the line being filled, a unit of the model, a
keep waiting for a page, a line pushed back on `Input` -- it holds three kinds
of thing, and they are kept apart (Shmuel, 29 December 2026):

1. **characters and clusters**: Unicode characters in logical order, grouped
   into grapheme clusters, with their **direction** (RTL, LTR) carried here,
   at the text, because direction is a property of the characters and their
   order and not an annotation about them (section 2.2);
2. **internal metadata**: markers that are part of the engine design. Some
   hold over a span -- the language, the script, the font and size, the
   revision code -- and some sit at a **point**: a **hyphenation point**,
   where a word may be divided, and a **mandatory break**, where a line or a
   page must end;
3. **external markers**: markers whose meanings are defined outside the
   engine. **Tags** above all -- the element a tag opened, a heading, a
   citation, a term. Some are **points**: an index entry, a
   table-of-contents target, a footnote reference, a cross-reference anchor.
   Others **hold over a span**: an element's own extent, which a tagged PDF
   and a DocBook element need as a start and an end rather than as a place,
   and instructions over a stretch of text, **no wrap** being the plain
   example -- this much is not to be broken.

**Each kind takes both forms.** Internal metadata holds over a span (the
language) or sits at a point (a hyphenation point), and so does an external
marker (a citation's extent; an index entry). The two questions are
independent, and an earlier draft of section 2.4 ran them together by writing
as though every external marker were a point.

**The division is by who defines the meaning** (Shmuel, 29 December 2026:
"internal metadata; markers that are part of the engine design, as opposed to
markers whose meanings are defined externally"). Both kinds are markers; what
separates them is whether this program's design says what one means. It says
what a hyphenation point means, and a mandatory break, and a font. It does not
say what `:cit.` means; a tag language says that, a document's author may say
it, and **a meaning a sink gives a tag is external too** -- that a particular
element becomes a given PDF structure type, or a given DocBook element, is the
sink's statement and not the engine's.

Two earlier attempts at this line were worse. One made the third kind a
species of the second; the other distinguished them by point against span,
which 2a and 2b refute. Referability survives as a consequence rather than the
test: an external marker can be the referent of something else -- an index
points at it, a cross-reference resolves to it -- precisely because something
outside the engine gave it a meaning to point at, while nothing says "see the
hyphenation point on page 40".

**A span marker may constrain what the engine decides inside it**, and no wrap
is the case that shows why the two kinds have to be held apart rather than
merged. The engine owns the break opportunities: it computes them, and the
hyphenation points with them, from the language and the text, as internal
metadata. A no-wrap span computes nothing; it forbids the engine to use what
it computed, over an extent the source chose. The engine's own decisions are
what is being constrained, which is coherent only if the constraint is
recorded apart from the decisions -- and the engine must not answer a no-wrap
span by deleting the break opportunities inside it, since the span may end and
the same text be broken normally elsewhere: at a second width, in a table
column, in a macro used again.

Three rules follow, and they are the reason the division is worth drawing:

  * the engine may **compute, change and recompute internal metadata** as it
    pleases. Hyphenation points are found when a language is known and found
    again when it changes; nothing is lost, because the engine is what gave
    them their meaning in the first place;
  * the engine must **carry an external marker unexamined and unaltered**,
    including one it does not understand. It did not define the meaning, so it
    is not in a position to decide the marker is redundant, and dropping one
    is the lossy mapping that PERSONAL-RULES.md forbids without a case made
    and signed off: what is lost is whatever the thing meant to whoever
    defined it;
  * a **sink-specific meaning lives in that sink's module**. The core holds no
    table from tag to PDF structure type or DocBook element, because such a
    table is a statement about one sink; what the core holds is the marker,
    and each sink reads it.

What is lost when each goes follows. Drop a hyphenation point and the line
breaks worse; drop the language and the wrong hyphenator runs; both are bad
typesetting, and the text still says what it said. Drop an external marker and
the document no longer says what its author said: the PDF has no structure,
DocBook has no element to choose, the index has nothing to point at and a
cross-reference resolves to nothing.

`Counters` is local for the same kind of reason read the other way: a head
level numbered 3.2.1 on one pass must be 3.2.1 on the next, and it will be
only if the counters start the pass where they started the first one. Carrying
them over would number the second pass's headings from where the first pass
left off. They are here, and not in `Composition`, because they belong to the
document's order rather than to the page being built: a counter advances when
a heading is met, whatever page it lands on.

**The heavy lifting is here** (Shmuel: "most of the heavy lifting, e.g.,
hyphenation, will be tied to the local state"), and the rest of section 1.2
is about why.

##### The formatting environment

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
| `Saves` | the stack of unnamed saves and the named ones, each holding what the saving event saves **and the kind of construct that opened it**, since a document can read both the kind and the whole stack (section 1.2.5) |
| `Composition` | the line being filled, the vertical position, the column, and each open keep, float, footnote or named area with its own; it answers how many lines are left in the column, on the original's own terms (section 1.2.5) |

"Environment" names one thing here and keeps the original's meaning, which is
user-visible in `.SA` and `.RE`: the **formatting** environment, this section.
What an earlier draft called the caller's environment -- the library chains,
the message sink, the devices -- is invocation state (section 1.2.1), and
calling it an environment was half of why the settings looked as though they
belonged outside the workspace.

#### 1.2.4 How a symbol name is cased

A document's own symbols are **case-sensitive**, and the `$` symbols are not.
The original states both in the `.SE` remarks: "In symbol names, uppercase and
lowercase letters are considered to be different; thus the symbols symbol1,
Symbol1, and SYMBOL1 are three distinct symbols. Symbols whose names start
with the dollar sign ($) are system symbols, and they exist only in an
uppercase form. These symbols can be entered in lowercase, but they are folded
to uppercase before being resolved" (SH35-0070-07, `.SE [Set Symbol]`).

So the symbol table is keyed by the name as written, with one rule over it:
**a name beginning with `$` is folded to uppercase before it is looked up, and
no other name is folded.** `&foo` and `&FOO` are two symbols; `&$pass` and
`&$PASS` are one. The fold is at resolution, not at definition, because the
`$` names are the formatter's and a document never defines one.

Two neighbouring rules are not this rule, and this implementation keeps them
where the original put them:

| What | Folded? |
|---|---|
| macro names | **yes**, always: "Because macro names are only in uppercase, names are folded to uppercase before the library is accessed" (`.DM`) |
| a symbol named by `.GS ATTVAL` or `OPTVAL` | **yes**, "unless the AS parameter and a specific symbol name are given. In that case, the symbol name is used exactly as given" (`.GS`) -- which is how a tag sets a macro-local symbol such as `&*xyz` |
| a shading or link name | not a symbol at all, and "not case sensitive" (`.SD`, `.BX`, the link names) |

Nothing here is relaxed in the name of tidiness. A document that uses `&Fig`
and `&fig` for two things is using two things, and folding them together would
silently merge them; that is the kind of helpfulness that loses text.

#### 1.2.5 The system symbols, case by case

Taken one at a time rather than as a class (Shmuel, 29 December 2026: "look at
system symbols case by case"), because they do not all belong to the same
component.

**A system symbol is a document's name for part of a component's state.** It
is not a thing beside the state, reporting on it: "a computed value is
computed from something and is part of the state of that something" (Shmuel,
29 December 2026). `&$IN` is not a view of the page environment; it **is** the
page environment's indentation, under the name a document uses for it. Whether
a component materializes such a value as a field or derives it when asked is
that component's own business, invisible from outside and no part of this
division. An earlier draft of this section called most of them "views, not
stored values", which put them outside the thing they are part of and made a
representation choice look like a classification.

So this section answers one question per symbol -- which component holds the
state it names -- and the tables below are read that way. The original groups
them in seven tables of its own (SH35-0070-07, Tables 17 to 23), and the
grouping is nearly the answer.

Two things follow at once. A document that reads `&$IN` inside a keep gets the
keep's indentation with no code written for the case, and that is now a
tautology rather than a happy result: the keep saved the environment, the
indentation is the environment's state, so it was saved. And the interface
needs no accessor per symbol -- `Active` and `Page_Environment` already carry
what the names refer to.

| State named | Which component | Names the original uses |
|---|---|---|
| the logical and physical device, and the output destination | invocation state | `&$LDEV`, `&$PDEV`, `&$OUT` (Table 18) |
| the options the run was given | invocation state | `&$ASCI`, `&$DCF`, `&$DDUT`, `&$EQ`, `&$INDX`, `&$LIB`, `&$PARM` (Table 19) |
| margins, page size, line length, indentation, running heads and feet | local state: the page environment | `&$AM`, `&$BM`, `&$BO`, `&$BE`, `&$CL`, `&$IN`, `&$IR`, `&$LL`, `&$OF`, `&$PL`, `&$PW`, `&$RH`, `&$RF`, `&$TM` (Table 20) |
| the formatter's current settings | local state: the active environment | `&$CONT`, `&$CW`, `&$GML`, `&$EGML`, `&$PN`, `&$PS`, `&$RB`, `&$SU`, `&$TAB`, `&$TAG`, `&$VR` (Table 21) |
| the current font | local state: the active environment | `&$TYPEFACE`, `&$TYPESIZE`, `&$TYPEITAL`, `&$TYPEWGT`, `&$CODEPAGE`, `&$MAXA`, `&$MAXD` (Table 22) |
| the file being read | local state: `Input` | `&$FNAM`, the current input file name |

Five cases do not name a setting, and each tells the design something it would
otherwise have had to guess.

1. **The date and time are part of the invocation's state, and the clock is
   read once.** `&SYSYEAR`, `&SYSMONTH`, `&SYSDAYOFM`, `&SYSDAYOFW`,
   `&SYSDAYOFY`, `&SYSHOUR`, `&SYSMINUTE` and `&SYSSECOND` (Table 17) name
   when the run was invoked, which is why they belong to invocation state and
   why nothing may consult the clock again. Reading it at each substitution
   would print two dates in a document formatted across midnight and two times
   on the same page of a two-pass run, and would make the output of a test
   unrepeatable. Here the component has no choice about materializing the
   value: a derived one would be a different value each time.

2. **`&$LC` is part of `Composition`'s state.** The original defines it as
   "the number of lines remaining in the current column, excluding unplaced
   keeps, floats, footnotes, tables, widow zones, and partial lines". Whether
   composition keeps that number or works it out from the vertical position
   and the unplaced material is its own affair; what the design must say is
   that the number is composition's to answer, with that exclusion list, at
   any point -- so composition is not a buffer the formatter alone touches. It
   is the only system symbol naming composition state, and one is enough.

3. **`&$ENV` and `&$ENVARRAY(n)` make the nesting public.** `&$ENV` reports
   which kind of formatting environment is active -- the original's values are
   `BODY`, `FL`, `FN`, `KP`, `RF`, `RH`, `IBP`, `AR`, `FNL`, `TA` -- and
   `&$ENVARRAY` is "an array that shows the different levels of the formatting
   environments". A document can therefore read the whole stack and ask
   whether it is inside a footnote inside a table. So `Saves` (section 1.2.3)
   must record, for every level, the kind of construct that opened it, and be
   addressable by level from a document. That is not an internal convenience
   to be shaped freely: its depth and contents are observable, and the
   specification says so.

4. **`&$PASS` names the pass's own state.** It is the number of the pass now
   running: the one piece of state that is neither frozen, nor carried over,
   nor about a line or a page. The workspace holds it because the pass is the
   workspace's; `Begin_Pass` sets it and nothing else writes it. `&$PSNO` is invocation state -- the number of
   passes asked for -- except under `passes=settle`, where section 1.4 of
   script-command.md has already ruled what it answers.

5. **A symbol for an option this implementation does not have answers
   truthfully rather than being undefined.** `&$UNF` and `&$SEPM` name the
   state of `UNFORMAT` and `SEPMASTR`, which are not carried over (script-command.md
   section 5). They are not left undefined, because the original leaves an
   undefined symbol in the line as text, which would put the characters
   `&$UNF` into somebody's document. They answer the state that is the case:
   nothing is unformatted, there are no separator pages. A document that
   branches on them takes the branch that is correct here.

`&$PDEV` needs a ruling of its own, and this is it: its values in the original
are physical printer names, most of them AFP page printers, which are out of
scope (document-processor.md section 9). It answers the name of the device
description in force, which is what a document asking it actually wants to
know -- what it is being formatted for -- and the original's model numbers are
not reproduced.

Finally, the table-of-contents and index symbols (Table 23: the heading
strings, the page-range separator, the page-list separator) name no other
component's state at all. They are ordinary symbols with documented defaults
that a document may set, so they live in `Symbols` with everything else a
document sets. They
should not be mistaken for the collection itself: the headings and the page
numbers are in the table-of-contents working file (section 1.2.2), and these
symbols only say how that collection is to be headed and punctuated when it is
placed.

### 1.3 What crosses a pass boundary

The three components of section 1.2 *are* the answer, which is why they are
the division the workspace is built on and not a commentary on it:

| Component | Across a pass boundary |
|---|---|
| invocation state | unchanged: it was frozen before pass one and no pass may touch it |
| global state | carried over, which is what makes it global |
| local state | gone: a pass begins in the initial formatting environment, with the save stack and the named saves empty, nothing composed, the input stack holding only the primary input, the counters at their starting values and no model |

The initial formatting environment is built from invocation state -- the
logical output device and the profile -- so it is the same at the start of
every pass, and a pass begins where the first one began.

What a pass hands the next is therefore the symbol table, the definitions, the
working files with their bindings, the dictionary addenda, and the two records
kept for reporting. Nothing else, and nothing hidden: if a
formatting decision depends on something a previous pass did, that something
is in global state by name, where a reader can find it.

A non-writing pass lays out pages in full. It must: a page number has no value
until the page has been laid out, so the work is the same and only the writing
is withheld.

### 1.4 Settling

`passes=settle` repeats passes until one changes nothing, then runs one more,
which writes. "Changes nothing" is a question put to the whole of global
state, because global state is what one pass can tell the next
(section 1.2.2):

  * no symbol ended the pass with a value different from the one it started
    with -- a symbol set again to the same value has not changed; and
  * no working file ended the pass with a sequence different from the one it
    started with.

Both are needed, and an earlier draft asked only the first. A table of
contents is a working file, not a symbol (section 1.2.2), so a pass that moved
a heading on to another page would change that file and need not change any
symbol: asking only about symbols would call such a run settled while the next
pass would still have produced a different document. The limit,
`passes-limit=`, is a count of passes and not of anything in the workspace.

When the limit is reached, the message names what oscillated -- the symbol and
the values it took, or the file and the lines that differ -- which both parts
can say because each keeps what it held at the start of the pass beside what
it holds now.

### 1.5 `.WF`, and reading back what it wrote

`.WF` writes lines to a file-id -- `DSMUTWTF` by default, another where `.DD`
has bound one -- and the original's own guidance is to imbed what was written,
in the same document (SH35-0070-07, `.DD` remarks: "use DSMUTWTF and .WF IMBED
to imbed any member that is written by .WF any time in the document"), with
`.WF IMBED` a parameter of the control word for exactly that. So reading back
is not an edge case to be tolerated; it is what the facility is for.

The design makes writing a workspace operation, and gives each working file
two sequences, which is the whole of the mechanism:

1. `.WF` appends to the sequence the **current pass** is building for the
   file-id it is bound to. This happens on every pass, as the control word is
   met.
2. `.WF IMBED` pushes the sequence the **previous pass** left. That is what
   makes a forward reference work: a table of contents written while the
   headings go by on one pass is complete when it is imbedded at the front of
   the document on the next. On the first pass there is no previous sequence
   and the imbed reads nothing, which is why a document with a table of
   contents needs two passes at all.
3. `.WF ERASE` empties the sequence being built.
4. At the pass boundary the sequence just built becomes the previous one.
   Nothing accumulates across passes, so a file written on every pass holds
   one pass's worth of lines and not two.
5. The **file** is written once, from the sequence left at the end of the last
   pass. Whether that appends to what the file held or replaces it is the
   specification's business (script-command.md section 2.3), not the
   workspace's: the workspace hands over a sequence of lines.

**What the manual settles and what it does not.** SH35-0070-07 gives the file
and the control word -- `DSMUTWTF`, `DSMUTTOC`, `.WF IMBED`, and the advice to
imbed what `.WF` writes -- and it gives the reason for a second pass. It does
not say, in so many words, what an imbed reads when the same pass has already
written to the file. The two-sequence rule above is this design's answer, and
it is the one that makes the facility the manual describes work; a document
that writes and imbeds within one pass is the case to test it against
(section 5).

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
  * **Not the editors' workspace** (section 1.7).

An earlier draft had a third bullet here, denying that the workspace is saved.
Nothing in DCF asks for it to be, and the bullet was answering a question an
editor raises -- an editor's workspace *is* saved, to a member -- which had
leaked in from the comparison in section 1.7 (Shmuel, 29 December 2026: "it
read like a leak from an editor"). A formatting run has nothing to resume
from and nothing to serialize: what outlives a pass is the working files, and
those are files already (section 1.2.2). The bullet is gone rather than
rewritten, with the invented `--show-workspace` option that had crept in with
it: an option is observable from outside the program, so it is the
specification's to state and not this document's to invent.

### 1.7 What DCF shares with the editors

framework.md section 4.2 settled that ISPF and Wylbur share one workspace and
left open whether DCF joins them. This section answers that question, and
nothing else belongs in it: the answer is no for the workspace and yes for one
part of it.

An editor's workspace holds the lines a user is editing, and the history to
undo them; this one holds the state of a formatting, most of it reset at each
pass, and a pass that goes wrong is repeated from the source rather than
undone. There is no abstraction over the two that is not an empty word.

What they **do** share is one part: a **line sequence** -- ordered lines with
physical positions, and insert, delete, replace and append over them. The
editors' workspace is built on one; DCF uses one for each working file's
sequences (section 1.5) and for any source read from one rather than from a library. So
the shared package is `Lines`, not `Workspace`, and framework.md section 4.2's
ruling that line operations belong to a workspace and not to the simulated PDS
is where it already puts the structure.

**Sequence numbers are not part of what they share.** In DCF a sequence number
has one role: to identify the referent of a message (Shmuel, 29 December
2026). Nothing in the formatter orders, finds or writes back a line by one; it
is what a message quotes so a reader can go to the line it is about. In an
editor a sequence number is a position, a key and the thing written back, and
that difference is one more reason the two workspaces are not one.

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

    --  invocation state (section 1.2.1): read-only for the run's whole life
    function Settings_Of (W : Workspace) return Settings;
    function Chain       (W : Workspace; Role : Library_Role) return Chain_Id;
    function Device_Of   (W : Workspace) return Devices.Device;
    function Metrics_Of  (W : Workspace) return Font_Metrics.Metrics;
    function Sink        (W : Workspace) return Message_Sink_Id;
    function Dialect_Of  (W : Workspace) return Dialect_Id;

    --  global state (section 1.2.2): carried over between passes
    function Symbols     (W : aliased in out Workspace) return Symbols_Ref;
    function Definitions (W : aliased in out Workspace) return Definitions_Ref;
    function Files       (W : aliased in out Workspace) return Files_Ref;
    function File_Ids    (W : aliased in out Workspace) return File_Ids_Ref;
    function Dictionary  (W : aliased in out Workspace) return Dictionary_Ref;
    function Performed   (W : aliased in out Workspace) return Performed_Ref;
    function Messages    (W : aliased in out Workspace) return Messages_Ref;

    --  local state (section 1.2.3): rebuilt by each pass
    function Input       (W : aliased in out Workspace) return Input_Ref;
    function Model       (W : aliased in out Workspace) return Model_Ref;
    function Counters    (W : aliased in out Workspace) return Counters_Ref;
    function Active      (W : aliased in out Workspace) return Active_Ref;
    function Page_Env    (W : aliased in out Workspace) return Page_Env_Ref;
    function Translations(W : aliased in out Workspace) return Translations_Ref;
    function Composition (W : aliased in out Workspace) return Composition_Ref;

    type Environment_Kind is            --  what &$ENV reports
      (Body_Text, Float, Footnote, Footnote_Leader, Keep,
       Running_Heading, Running_Footing, Named_Area, Table, In_Block_Page);
    function Kind_Now (W : Workspace) return Environment_Kind;
    function Depth    (W : Workspace) return Natural;
    function Kind_At  (W : Workspace; Level : Positive)
                      return Environment_Kind;
    function Lines_Left_In_Column (W : Workspace) return Natural;

    type Saved_Part is (Active_Only, Active_And_Page);
    procedure Save    (W : in out Workspace; What : Saved_Part;
                       Kind : Environment_Kind; Named : String := "");
    procedure Restore (W : in out Workspace; Named : String := "";
                       Broke : out Boolean);
    procedure Restore_Initial (W : in out Workspace);

The parts are reached through the workspace and are never passed around on
their own. A control word needs several of them at once -- `.SE` needs
`Symbols` and `Messages`, `.IM` needs `File_Ids`, `Input` and `Messages` --
and a procedure that takes five parts is the shape in which parts start being
reached some other way.

`Save` and `Restore` are the whole of section 1.2.3's mechanism, in one place
rather than in each construct that saves. `What` is why: a keep, a float, a
running head or foot, a footnote, a table and a named area pass `Active_Only`
and `.SA` passes `Active_And_Page`, so the difference between them is an
argument at one call and not a second code path. `Kind` is the other argument
the original obliges us to carry, since a document can read it back
(section 1.2.5); `Kind_Now`, `Depth` and `Kind_At` are how `&$ENV` and
`&$ENVARRAY` are answered, and `Lines_Left_In_Column` is `&$LC`. Those four
are in the interface because a document can ask them, not because the
formatter needs them. `Named` empty means the
unnamed stack. `Broke` tells the caller that restoring changed the column
definition or the formatting mode and so caused a break, which the caller must
know because the break is in its output, not in the workspace's.

`Restore_Initial` is `.RE` with nothing saved, and the floor of the stack.

`Begin_Pass` does the emptying of section 1.3, so that the table above is one
procedure and not a rule each part remembers for itself. `Settled` asks
`Symbols`. `Outcome_Of` builds what script-command.md section 8 gives a
caller that is not a shell.

## 2. Text: Unicode and direction

Text crosses nearly every part of the program: it is decoded from a source,
stored in a symbol, substituted into a macro, laid into a line, kept in the
model and handed to a renderer. What survives that journey is whatever the
weakest holder on it kept, so the representation is settled once, here, and
every part holds text that way (Shmuel, 29 December 2026: "the data
structures must accommodate bidi and Unicode").

### 2.1 What a run of text is

A **run** is a sequence of Unicode characters in **logical order** -- the order
in which they are read aloud -- grouped into grapheme clusters, carrying its
direction, together with its internal metadata and the external markers that
fall within it. Those are the three kinds of section 1.2.3, and the run is
where they meet: the characters and their direction, the internal metadata --
over the whole run, or at points in it, as a hyphenation point and a mandatory
break are -- and the external markers at their positions. Neither set is a fixed list; both are open
to additions, since a PDF renderer, a DocBook renderer and a text renderer
need different things and none of them can recover what the formatter
dropped.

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
designed by Shmuel Metz in 1975-76 -- `.TD` text direction, `.JD` justify
direction, `.ID` input direction, `.DR` output direction
(document-processor.md section 2).

**The facility here is nevertheless ours to design, and the context is
Unicode** (Shmuel, 29 December 2026: "we need to invent bidi handling in the
context of what unicode provides. My waterloo enhancements are suggestions
whose utility with unicode must be shown"). An earlier draft of this section
had it backwards: it said the facility was not ours to invent and that this
implementation accepts those four control words, which would have inherited a
1975 design into a program whose text is Unicode and whose reordering is the
Unicode bidirectional algorithm. What Unicode provides is the starting point,
and it provides a great deal that did not exist then: the `Bidi_Class` of
every character, the algorithm itself, paragraph levels, the isolate
characters for an override, `Bidi_Mirrored` for brackets, and the convention
that storage is logical order.

So each of the four is a **candidate**, and each has to earn its place by
doing something the algorithm and the isolates do not already do. The
questions, which section 5 keeps open until there are documents to answer them
against:

| Candidate | What it would add | What has to be shown |
|---|---|---|
| `.ID` input direction | that the **source** is in visual order, to be converted as it is decoded | nothing in Unicode does this: a visual-order file has to be declared as one, and the declaration cannot be inferred reliably. This is the strongest of the four, and the conversion point is `Input` (section 1.2) |
| `.TD` text direction | a base direction for what follows | whether it does more than set the paragraph's base level, which the algorithm already takes, and what it should mean mid-paragraph |
| `.JD` justify direction | which margin a line is aligned on | whether this is a direction question at all, or the alignment question `.FO LEFT`/`RIGHT` already asks, in which case it is formatting and not bidi |
| `.DR` output direction | whether the device is handed reordered text | this one is about the device, not the text, and section 2.2's last bullet already treats it that way |

Two things are settled whatever the four turn out to be worth. A document
written for DCF alone says nothing about direction, so there must be a base
direction for it to inherit. And visual order, wherever it is declared, is
converted as the line is decoded, so that it exists at one point in the
program and nowhere after it.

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
a user editing the source can count to. A width is in cells. Octets are never
a unit of either.

**The characters that take no width are the reason the three units cannot be
collapsed**, and an earlier draft of this section mentioned combining marks
only in passing. They are not a detail:

  * a **combining mark** (`Mn`, and `Me`) is a character, is part of the
    grapheme cluster its base begins, and is zero cells wide. Pointed Hebrew
    and vocalised Arabic are mostly these, so a formatter that gave each a
    cell would break such a line early by the number of points on it;
  * a **zero-width character** that is not a mark counts the same in cells and
    differently in every other way: the joiner and non-joiner (ZWJ, ZWNJ)
    decide whether neighbours join and may not be dropped or reordered; the
    bidi controls and isolates are text, not formatting the model may discard;
    a variation selector binds to the character before it; a zero-width space
    is a break opportunity that is not a blank, and a zero-width non-joiner is
    not one;
  * a **wide or fullwidth** character (East Asian `W` or `F`) is two cells,
    as device-description.md section 2 has it;
  * **no break falls inside a grapheme cluster**, which is what the unit is
    for: not between a base and its marks, not between a joiner and what it
    joins, not inside a flag or an emoji sequence.

**A symbol's length is in characters**, which the language's own documentation
must state, since the original's is in octets and a document that computed a
width from `&L'` got a different answer. This is a change, and it is the right
way for it to change: the alternative is a length nobody can use for anything.

**Normalization is a separate decision, and the dictionaries force it**
(Shmuel, 29 December 2026: "the hyphenation dictionary may require
normalization"). The same word can be spelled in more than one sequence of
characters -- a precomposed letter, or a base with a combining mark after it --
and the two are equal to a reader and different to a comparison. A hyphenation
or spelling dictionary looked up by one spelling therefore misses the other,
silently: a word is reported unverified, or is not hyphenated, with nothing to
say why. So a normalization form has to be chosen and applied on both sides of
every lookup, to the word taken from the text and to the dictionary as it is
loaded, and the dictionaries this project builds have to say which form they
are in. Which form, and whether the text the document holds is normalized at
all or only the lookups are, is open (section 5). What is settled is that the
text the document wrote is what the model holds: normalizing a document's own
text would change what it said, and the lookup can normalize a copy.

### 2.4 What each part must therefore hold

| Part | What the rule comes to |
|---|---|
| `Symbols` | a value is a run, not a string of octets; the length operator counts characters |
| `Definitions` | macro text is characters, so a macro may be written in any script |
| `Input` | a line arrives as characters; the line number is the source's, the column is in characters |
| `Working_Files` | lines are held in logical order, so `.WF IMBED` reads back the text that was written and not a rendering of it |
| `Composition` | the line being filled is a sequence of runs, not an array of characters: a line may be part Hebrew and part English, and the break decision needs both |
| `Translations` | a `.TI` or `.TR` table maps characters to characters, so it is not a 256-entry array and cannot be one |
| `Model` | a unit holds runs, and carries the paragraph's base direction as an attribute of the paragraph |

Everything that sits at a point -- an external marker, a hyphenation point, a
mandatory break -- keeps its position through every operation that moves the text around
it. Splitting a run at a line break splits them with it, each staying between
the characters it was between; concatenating two runs keeps both sets; and a
break is never taken between a marker and the character it marks, for the same
reason it is never taken inside a cluster (section 2.3).

Everything that holds over a span -- an element's extent, a no-wrap span, a
language, a font -- keeps its **bounds**, which is a different operation from
keeping a position. Splitting a run inside a span leaves the span covering
both pieces, so a citation broken across two lines is still one citation and a
tagged PDF still has one element; nesting is kept as the source had it, since
an element within an element is not the same document as two elements side by
side; and a span whose text is moved, into a keep or a footnote, moves with
it. No break is taken inside a span that forbids one, which is what no wrap
says, and a no-wrap span longer than the column is a condition to report --
naming the span, its text and the column width -- not a line to let run on
quietly.

A renderer that has no use for a marker ignores it, which is not the same as the formatter
dropping it: the formatter never does, since it did not define what the marker
means (section 1.2.3).

The hyphenation points earn their place in the structure rather than in the
line-breaking code, and the reason is the heavy lifting of section 1.2.3.
Hyphenating a word is the expensive step; a paragraph is broken more than
once, because a keep that does not fit is laid again, a table column is
measured and set, and a document formatted to a second width re-breaks every
paragraph. Points found once and carried with the run are found once per word,
not once per attempt. A mandatory break is there for the opposite reason: it
is not a candidate the breaker may weigh, and recording it with the text keeps
the breaker from having to ask what put it there.

Line breaking is over the characters of the paragraph by the Unicode
line-breaking algorithm, not by blanks alone, so that a script without blanks
between words can break at all; hyphenation is per span, by the span's
language, and a span whose language is not known is not hyphenated rather than
hyphenated wrongly.

### 2.5 The capacity limits, one at a time

**A limit is not retained by default, and retaining one is justified case by
case** (framework.md section 8, rule 16, Shmuel, 30 December 2026). What
decides it is what depends on the number, not whether the manual states it and
not whether a document can see it. This section is the case for each of DCF's,
and a limit this implementation enforces with no case made for it is named
here as that, not left to look settled.

| Limit | Kept? | What depends on the number |
|---|---|---|
| **Symbol value: 256 characters** | **No** | The input line. "The maximum number of characters in an input line is 256 after all symbols have been resolved" (SH35-0070-07), and the value limit is that limit; message 585 E is how the original says so. A line arrives here through the record I/O service, whose length comes from the source, so there is no 256 to enforce -- and the original's 256 are octets of EBCDIC, not characters |
| **`.MG` message code: 16 characters** | **No** | Nothing. The code is printed and compared, for the once-only rule of script-command.md section 6, and no table is keyed by its length. The severity rule is untouched: the last character of the code is still the severity letter, whatever the code's length ([terminal.md](terminal.md) section 5) |
| **`.RD` restricted to the 2741, and to CMS** | **Not a limit to keep or drop** | The device and the environment are both gone. `.RD` behaves as the original behaves when the output is not typed at a terminal, which is the whole of its effect here (terminal.md section 4) |
| **Message identifier as a parameter** | **No** | A 3270 line is 80 columns wide (script-command.md section 6: "ours has no such excuse"). A message goes to a stream here, and nothing else depends on the width |
| **Symbol and macro name: 10 characters** | **Yes** | The meaning of input that exists. The original resolves `.cecenter this line` as `.ce center this line` -- but only "If you omit the first blank and the control word name and first parameter together form a valid macro name, the macro is processed rather than the control word" (SH35-0070-07). Admitting an eleventh character enlarges the set of strings that are valid macro names, so a line a document already has could be read as a macro call where the original read a control word and its parameter. That is a change in meaning, not in capacity, which is what earns the limit its keep |
| **`.IM` and `.AP` tokens: `&1` through `&14`** | **Yes** | The same thing, from the other direction. "All global symbols are considered text character strings if undefined as symbols" (SH35-0069-3), so `&15` in a document today formats as the characters `&15`. Defining a fifteenth token would silently replace that text with a value. A document that passes sixteen tokens and prints the sixteenth as text is unlikely, and "unlikely" is not "cannot", so the number stays and the reason is written down |
| **Recursion: 99 opens of one macro** | **Yes, as a setting** | Nothing in a document depends on 99; what depends on there being a bound is the program's own termination. The original stops there (583 S) and so does this, as a setting rather than a constant, because the Reference points a document that needs more at rebuilding the original (macros.md section 5) |
| **Nesting: 255** | **Yes, as a setting** | As above, and with the discrepancy macros.md section 7 records: the Reference counts macros open at once, message 584 counts nested calls |
| **Comparand: 255 characters** | **No** | Nothing. `.IF` pads the shorter comparand to the longer with blanks and compares; a longer pair compares the same way, and no document can tell that a limit was there except by exceeding it ([conditions.md](conditions.md) section 3) |
| **`.CS` section codes: 1 to 9** | **No** | Nothing. A document using codes 1 to 9 is unaffected by there being more, and the nine were a decimal digit in the syntax. A code must still be written where the original wrote one (conditions.md section 4) |
| **Imbed nesting: 16 levels, 16 files open** | **Yes, as a setting; the second figure not at all** | Nothing in a document depends on sixteen: no input means one thing at fifteen levels and another at seventeen, and deep nesting fails rather than formats differently. What depends on there being a bound is termination, so a settable depth with a far larger default is kept as a runaway guard. The count of files open at once described a table of control blocks and goes with it ([input-stack.md](input-stack.md) section 6) |
| **File-id: 8 characters** | **No** | Nothing. It is the internal name the original prints in messages, trace output and `NUMBER` identifiers, and every file-id in a document that exists is already eight or fewer, so widening it cannot change a meaning. A message naming a file can be wider here (input-stack.md section 6) |
| **Label: 8 characters** | **No** | Nothing. A label is introduced by `...` and named by `.GO`, and ends at a blank in both, so a longer one cannot change what a line that exists already means -- the test the macro name's ten characters passed and this fails ([labels.md](labels.md) section 5) |
| **Macro line subscript** | **No limit here** | Neither manual gives one, so this implementation does not invent one: a subscript is `Positive` |
| **Symbol value, octets** | **No limit** | Nothing depends on a value's storage here, where the original's was a fixed field |

Two of these are kept for one reason, and it is worth stating plainly because
it is the reason a reimplementation has to look for: **relaxing the number
would change what existing input means.** Shmuel's own example is the shape of
it -- "relaxing the 8 character limit for set symbols in IEUASM would break
SysGen" -- and it is why "the manual says 10" is not an argument and "a
document can see it" is not either.

## 3. The run

    source -> decode -> tags -> control words
                                      |
                               document model
                                      |
                     text | PDF | DocBook | Markdown

**The arrow runs one way: a tag invokes a macro, and the macro is control
words** (document-processor.md section 4). Control words do not invoke tags.
An earlier draft of this section had them calling each other, which is wrong
and would have put a cycle in the design where there is none: a tag is a name
that resolves to a macro, and what that macro contains is control words, text
and further tag invocations -- but no control word names a tag or causes one
to be invoked. Control words can define, enable and disable tags; that is not
invoking one. Choices that depend on the output format stay in that format's
module.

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
| the workspace | everything about the run: the settings and the chains as invocation state, and the two dynamic components (section 1) |

`Open` takes the settings and the chains because they are what a caller has to
say; from then on they are inside, frozen, and the workspace is the only thing
any part of the formatter is given.

### 3.1 Ending a block tag

document-processor.md ("Where a block tag ends") settles what this must do,
and a draft of this section got the facts wrong in a way worth recording: it
treated `:efoo.` and `::foo.` as two alternative forms that a library would
declare and the parser would then expect. They are not alternatives. The
end-tag delimiter is the processor's, initially `::` and set by `.DC GML`;
the `e` prefix is a tag set's way of **naming** tags, and the parser has no
business knowing about it.

That makes the design smaller, and it falls on the right side of
section 1.2.3's division:

| | What it is | Whose meaning | Where it lives |
|---|---|---|---|
| the end-tag delimiter, `::` by default | a delimiter the scanner matches | the engine's: `.DC GML` defines it, and one character turns end tags off | the scanner, with the other defined characters |
| a tag named `efoo` | an ordinary tag name | the library's, which defines the tag and says it ends `foo` | the tag table |

So the scanner reports what it found -- a tag, an end tag, their names and
positions -- and the tag table says what that tag is. A name beginning with
`e` is looked up like any other name: a library with a tag `eq` has a tag
`eq`, and nothing has to disambiguate it against an end of `q`, because the
parser never guesses that an `e` means an end. The two mechanisms coexist in
one document without interacting.

Three pieces of state go with it, all of them defined characters the document
may change as it runs, so they belong to the active environment of
section 1.2.3 and are saved and restored with it: the tag delimiter, the
end-tag delimiter or its absence, and the markup/content separator.

Only the scanner and the tag table know any of this. Below them there is an
external marker with its extent (section 1.2.3), which is what a tagged PDF
and a DocBook element need, and nothing downstream can tell how the source
spelled the end. That is the test of where the work belongs: a renderer able
to tell would be a renderer that had to care.

### 3.2 A proposal: `.DD` and `.IM` for libraries

Raised by Shmuel, 29 December 2026 ("enhance .DD and .IM for libraries?"), and
recorded here with what the original does, because the answer is a departure
and has to be argued rather than assumed.

**What the original does.** `.IM` processes "the contents of a specified file"
(SH35-0070-07): a file, named as a file. `.DD` binds a file-id to a file --
file name, file type and file mode under CMS, a data set name under TSO.
Libraries enter nowhere in either. They serve one other purpose entirely:
`.LY` turns on retrieval of **unresolved** symbol values and macro definitions
from the libraries the `LIB` option named, and the `SEARCH` option supplies a
default type and search order. So a library is a place the formatter looks
when something is missing, never a place a document can point at.

**Why the gap is worth closing.** The thrust of this work is existing
documents (document-processor.md section 1), and those live in partitioned
data sets: a chapter is a member, not a file. A document that wants one named
member of one named library has, in the original, no way to say so -- it must
rely on search order resolving the name the way it did on the machine where it
was written, which is exactly the kind of dependence that stops a document
from formatting the same way twice. The write side already understands
members: the original's `.WF` replaces the member when the file-id it is bound
to is a PDS member. The read side cannot name one, and that asymmetry is the
gap. We also have the part already: the `pds` package, with its tests, and
library chains in invocation state (section 1.2.1).

**What it would take, if it is adopted.** Three constraints, which are what
make it a design question and not a small addition:

  * the existing forms keep their present meaning exactly, so the library
    form is new syntax a current document cannot reach by accident;
  * a document may name only a library the invocation gave it. A document that
    could name any library would be searching the file system from inside the
    source, which is a different program with different security;
  * one way to find a member, not two. If a member can be reached both by
    search order and by name, the two must not be able to give different
    answers in one run, and whichever is chosen has to be the one a message
    reports.

It is a departure from DCF, so it belongs in the specification as one, under
the rule that every departure is listed (document-processor.md). Not adopted
yet: section 5 keeps it open.

## 4. The types, and which are abstract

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

`Symbols`, `Definitions`, `Working_Files`, `Dictionary`, `Input`, `File_Ids`,
`Working_Files`, `Counters`, `Composition`,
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

Built on 29 December 2026 as `Devices` (dcf/src/devices.ads), with three
differences from the sketch above, each for a reason:

  * `Described` is a procedure `Read` with the refusals in the description it
    returns, and `Load` is the one that raises. A description wrong in six
    ways is reported once, and a function that raised could report only the
    first.
  * `Measurement` is fixed point, `delta 0.001`, not a floating size: a page
    is 8.5 inches and 13.2 inches, and a formatter accumulating binary
    floating error down a column would put the last line of some pages in the
    margin.
  * `Device` is not tagged and has no subclasses yet. The table of section 4
    lists `Line_Printer`, `Terminal`, `Page` and `None`, and nothing behaves
    differently by class so far -- `Class_Of` answers the question every
    caller has asked. The first renderer decides whether there is behaviour
    to dispatch on; until then a hierarchy would be four empty bodies
    (section 5, item 8).

`Source_Of` is in the interface and not only in a diagnostic, because the
refusals of device-description.md section 4 need it, and because a field's
provenance is the one thing a user asks about a description they did not
write. A draft of this paragraph also cited a `--show-device` option, which no
specification states: it was invented here, as `--show-workspace` was, and
naming options is not this document's business.

The formatter asks a `Device` for geometry and never for its name. A
`Renderer` takes the `Device` and may refuse it. That coupling runs one way,
and section 4.2 adds the second edge that runs one way too: the engine and the
renderer both ask `Font_Metrics`, and the renderer never answers the
engine.

### 4.2 Font metrics, and what a line is measured in (decided 30 December 2026)

Shmuel, 30 December 2026, on the sentence "everything this implementation
writes today is monopitch": **"that is a design flaw; fix it."** It was. What
follows is the fix, and the flaw it fixes is in this document and not only in
the code.

**What was wrong.** Section 2.4 says the line being filled is a sequence of
runs and that the break decision needs the font; section 1.2.3 says
hyphenation needs "the line length and the current font, to know whether the
word fits". Nothing anywhere could answer how wide anything is. The device
gives a list of font *names* (section 4.1) and the active environment holds
which of them is current, and that is the whole of what the engine knows about
a font. A design in which width cannot be asked for is a design in which
every line is a count of characters, so the only renderer it can ever carry is
one whose characters are all one width. That is not a renderer not yet
written; it is the model refusing to express the thing a document processor
exists to decide.

It also left two things in this document unanswerable. `&$MAXA` and `&$MAXD`
(section 1.2.5, Table 22) are the maximum ascender and descender of the
current font -- metrics, named by the original, readable by a document. And
the refusal of a no-wrap span "longer than the column" (section 2.4) is a
comparison between a width and a width.

**The fix, in three parts.**

**1. Composition measures in length.** `Composition` holds the line being
filled as runs, and what it accumulates is a `Measurement` -- the fixed-point
size and unit of section 4.1 -- not a count of characters. Every decision that
asks "does this fit" compares two measurements. A count of characters is not a
width and never was; it was a width in disguise, correct only where every
character has the same one.

**2. A cell is a unit, and a measurement in cells converts to a length only
through a font.** The specification measures a line device's `line-length` in
character cells and defines what a cell counts -- a combining mark none, East
Asian `W` or `F` two, every other character one (device-description.md section
2). That stays, and the first draft of this very section got it wrong by
saying a cell is "the advance of the font in force": a line device has no
font. Its renderer writes characters, and how wide a character comes out is
the *reader's* to decide, in whatever font their terminal or printer uses.

So `Cell` is one of the units a `Measurement` carries, beside the inch, the
centimetre, the millimetre, the point and the line, and the engine's
arithmetic is arithmetic within a unit. A cell converts to a length exactly
where a fixed-pitch font says what one cell is wide, which is a page device
with such a font and nothing else; everywhere else the conversion does not
exist and asking for it is refused, naming both units and the device. That is
also why a width in `c` is refused on a page device: there a cell is not a
unit of anything, a rule the specification states and this gives the reason
for.

A line device therefore measures in cells and lines throughout, and a page
device in length -- neither by a special case in the engine, which compares
measurements, but by what each device's description says its fields are in.

**3. A metrics service, read through the fonts chain.**

    type Metrics is limited private;                --  Font_Metrics.Metrics
    procedure Open (M : out Metrics; Chain : Chain_Id);

    function Known       (M : Metrics; Font : Font_Name) return Boolean;
    function Fixed_Pitch  (M : Metrics; Font : Font_Name) return Boolean;
    function Advance     (M : Metrics; Font : Font_Name; Size : Measurement;
                          Of_Text : Run) return Measurement;
    function Ascent      (M : Metrics; Font : Font_Name; Size : Measurement)
                          return Measurement;
    function Descent     (M : Metrics; Font : Font_Name; Size : Measurement)
                          return Measurement;

`Advance` takes a run and not a character, because the width of a run is not
always the sum of its characters' widths: a combining mark advances nothing,
a cluster is one advance however many characters it holds, and where a font
kerns, a pair is narrower than its two members. A per-character interface
would have had every caller rebuilding that, each slightly differently, which
is the shape of bug nobody finds until a document is a page longer than it
should be.

`Fixed_Pitch` is a property and not a second interface. Monopitch is common --
every terminal, every program listing, `Courier` in the shipped page
descriptions -- and it is tempting to give it a path of its own. That would
put a hole in the grid, which is the thing we do not do (framework.md section
8, rule 0c, orthogonality): a fixed-pitch font on a page device, a
proportional one where a document asked for cell alignment, a line of both --
each would need its own square and one would be missing. So every caller asks
`Advance`, and `Fixed_Pitch` earns its place twice: as an arithmetic shortcut
inside the service, where a run's advance is its cluster count times one
number, and as the fact a diagnostic needs when a document aligns columns at
character positions in a font that has no character positions. The original
only warns that "Mixing different fonts in a document may cause problems"; we
can say which font, which control word and which column.

**Where the numbers come from** is the `fonts` library role
(script-command.md section 2), whose chain the command already builds and
whose contents are ours: "these two roles hold this implementation's own
resources, the images and fonts its renderers can use". A font the chain does
not carry metrics for is not a font this program can set: `Known` answers
false and the run is refused, naming the font, the chain searched and each
part of it -- never defaulted to some other font's numbers, which would lay
out a document that cannot be printed.

**What this does to the coupling of section 4.1.** That section says the
formatter asks a `Device` for geometry and never for its name, a `Renderer`
takes the `Device` and may refuse it, "and that is the whole coupling". It is
no longer the whole of it, and the addition runs one way too: the engine asks
`Font_Metrics`, and a renderer reads the same `Font_Metrics`, so that what
was composed and what is drawn agree by construction rather than by two
tables kept in step by hand. A renderer never answers the engine.

**What each renderer composes in, therefore.** The text renderer's output
carries no widths, so its device's fields are in cells and lines and it asks
the metrics service for nothing at all -- the cell count is the
specification's own rule over the characters, which needs the Unicode
character database and no font. A page renderer's output carries widths, so
the engine asks for every advance in it. Both are the same engine composing
the same way, and the difference is in what their devices describe, which is
where a difference between devices belongs.

**Where the engine reaches it** needed no new ruling, and asking for one was
a question this document had already answered. Metrics are invocation state by
section 1.2.1's own test: fixed for the whole of a run, read once, belonging to
the run and not to what a document changes. So they sit in the workspace beside
the device, and `Composition` holds no reference of its own -- which also
answers "which metrics?" for a program formatting two documents at once, since
each workspace carries the fonts chain its own command gave it.

**What is still open** is not the interface but the data behind it: where the
metrics of the PDF base families are read from, and what a font name may be,
which is the shaping question (section 5, item 3). Those decide what `Open`
reads, not what anybody asks it.

### 4.3 How the tag record is carried (decided 29 December 2026)

One tree of tag occurrences, and each unit holds an index into it. Not a stack
copied into every unit.

    type Tag_Occurrence_Index is private;             --  Model.Tag_Records
    No_Enclosing_Tag : constant Tag_Occurrence_Index;

    function Recorded (Tag_Name             : String;
                       Attributes           : Attribute_List;
                       Declared_Category    : Tag_Category;
                       Written_At           : Source_Position;
                       Enclosed_By          : Tag_Occurrence_Index)
                      return Tag_Occurrence_Index;
    function Tag_Name_Of         (Occurrence : Tag_Occurrence_Index) return String;
    function Attributes_Of       (Occurrence : Tag_Occurrence_Index) return Attribute_List;
    function Declared_Category_Of (Occurrence : Tag_Occurrence_Index) return Tag_Category;
    function Written_At          (Occurrence : Tag_Occurrence_Index) return Source_Position;
    function Enclosing_Occurrence (Occurrence : Tag_Occurrence_Index) return Tag_Occurrence_Index;

A unit carries one field, `Produced_Within : Tag_Occurrence_Index`, and the
whole context document-processor.md requires -- name as written, attributes,
declared category, nesting, source position -- is read by walking
`Enclosing_Occurrence` from there.

**Why not a stack per unit.** The context is the same for every unit a tag
produces, and a tag produces many: each run of text, each line, each break
opportunity. A stack copied into each one stores the nesting depth over again
per unit and copies it again at every split, and a document model made of
short-lived units pays that cost continuously. One occurrence is recorded once
per tag in the source, not once per unit, so the tree is the size of the
document's markup rather than of its text.

**What the tree gets right that a stack does not.**

- Splitting a unit copies one index. The bounds rule of section 2.4 says a
  split leaves both pieces in the same spans; here both pieces are literally
  in the same context, not in two contexts that compare equal.
- Moving a unit into a keep or a footnote carries one index with it, so the
  context travels with the text as section 2.4 requires, with nothing to
  rebuild at the destination.
- Two units are in the same context exactly when their indices are equal.
  A renderer grouping units under one structure element asks that question
  constantly, and on stacks it is a comparison down the whole depth.
- A tag is recorded before its macro runs (document-processor.md), so the
  occurrence exists before any unit the macro produces, and those units point
  at it. The requirement that generated control words be children of the tag
  and not orphans is then a property of the structure rather than a rule
  somebody has to remember.
- An unrecognized tag is an occurrence like any other. Nothing in the tree
  interprets a name, which is what "nothing is normalized away" asks for.

**What it costs.** The tree lives as long as any unit that indexes it, which
in practice is the whole pass: a unit may outlive the close of the tag that
produced it, so nothing may be freed when a tag closes. It grows and is never
pruned within a pass. An occurrence is immutable once recorded, which is what
makes sharing it safe without copying, and the index stays valid across every
split, join and move.

**What this does not decide.** Whether the index is an index into an array or
an access type, and how attributes are stored in the node, are implementation
questions below this interface. Nor does it decide `Composition`'s structure,
which is the next item and wants a renderer.

## 5. What is not designed yet

Each is a decision that waits on work not yet done, named here so that nobody
takes the silence for a ruling. Settled since this list was written: which
Unicode library implements the algorithms, decided 29 December 2026 in
framework.md section 3.1 (ICU4C), which also fixes the Unicode version
`version` reports; and how the tag record is carried, decided the same day in
section 4.3 (one tree of tag occurrences, an index per unit); and font
metrics, decided 30 December 2026 in section 4.2, which also settled what a
line is measured in.

1. `Composition`'s own structure -- what a keep, a footnote awaiting placement
   and a running head are as types, and how many of them may be open at once.
   It wants the first renderer, since what is composed is what a renderer must
   be handed; [renderer-text.md](renderer-text.md) now says what that renderer
   may observe, which is half the question, and the other half waits on it
   being built. The division it sits in is settled (section 1.2.3); its inside
   is not.
2. Whether `Lines` (section 1.7) is one package or two, a sequence and an
   editing history over it. The editors decide that; DCF uses the sequence
   either way.
3. Shaping -- the glyph forms a script needs, and the fonts that carry them.
   It is a renderer's question, not the model's, since the model holds
   characters; it has to be answered before the PDF renderer is written, and
   it decides nothing above it. Since 30 December 2026 it is the data behind
   section 4.2's metrics service and not the interface: what `Open` reads for
   the PDF base families, and what a font name may be. What anybody asks the
   service is settled.
4. Which of Waterloo SCRIPT's four direction control words earn a place, and
   what each means in a program whose reordering is the Unicode algorithm
   (section 2.2). `.ID` has a job no Unicode mechanism does; the other three
   have to be shown to do something the algorithm and the isolates do not. It
   wants real documents that use them.
5. The normalization form for dictionary lookup, and whether anything but a
   lookup copy is normalized (section 2.3). It wants the first hyphenation
   dictionary.
6. What `.WF IMBED` reads when the same pass has already written to the file.
   The two-sequence rule of section 1.5 is this design's answer and the manual
   does not settle it; a document that writes and imbeds within one pass is
   the case that tests it.
7. Whether `.DD` and `.IM` are extended to name a library member
   (section 3.2).
8. Whether `Device` is a hierarchy at all. Section 4's table has four
   subclasses of it; the package built on 29 December 2026 has none, because
   nothing yet behaves differently by class and `Class_Of` answers what every
   caller asks. It wants the first renderer: a renderer refusing a device it
   cannot serve is the first behaviour that might dispatch.

9. **What a pass does when a macro ends the primary input.** A macro set in
   real use ran DCF as a two-pass job and stopped it "just as pass 2 started",
   with `.EF` issued under macro control, so that pass one's macros could
   collect figures from the document and write them to temporary files; a
   second two-pass run, with different macro definitions, then read those
   files alongside the document (reported to the project by a correspondent
   who wrote such a set, 30 December 2026). The design has `.EF` ending a
   sequence on the input stack ([input-stack.md](input-stack.md) section 4)
   and the passes of [script-command.md](script-command.md) section 3, but it
   does not say what happens when the sequence `.EF` ends is the primary input
   itself and a further pass was asked for. Three readings are open -- the run
   ends, the pass ends and the next begins, or the control word is refused --
   and a macro set of this shape is the case that decides it. Related: what
   `.WF IMBED` reads within one pass, item 6.
