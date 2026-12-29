# The PSCRIPT command

What the command has to decide, and what those decisions cost: which name
space a name belongs to and what resolves it, where a setting may come from,
how many passes a document takes and what may happen on each, and who owns the
state of a run.

Drafted by Claude (Opus 5) for the zOS-clones project, 28 December 2026, at
Shmuel's request ("design the script command; environment variables,
parameters, data structures, classes"), and twice rewritten the same day:
first after "there's no design here, only trivialities", when the draft was
option plumbing; then against the Release 4.0 reference, which he pointed out
was already on this machine.

**Sources, and the level is DCF Release 4.0.** That is the product's own
designation, from the title page and edition notice of the *SCRIPT/VS Language
Reference*, **SH35-0070-07**: "Release 4.0", Eighth Edition, September 1998,
program number **5748-XX9**, superseding SH35-0070-06, and applying "to all
subsequent releases of this product until otherwise indicated". So it is the
last level, not merely a late one, and "Release 4" below always means 4.0.

The reference is on disk twice over: as the PDF itself, in the indexed z/OS
3.2 publication package
(`Documents\IBM\zOS\V3R2\zOS320-Indexed-PDF-package-(2026-07-31)\`, 421
files, fifteen of them DCF), and as extracted text in the manuals catalogue
(`%LOCALAPPDATA%\manuals\z_OS_V3R2.text\`), which is what was read for this
draft. It is the authority for everything said here about the original, except
where the 1978 *User's Guide* SH20-9161-0 is named. Nothing is cited from a
manual that has not been read.

**What is readable, and what only exists.** Of the fifteen DCF manuals in the
catalogue, ten have usable text and **five are text in name only** -- one line
of form feeds: the Release 4.0 *Text Programmer's Guide* SH35-0069-06, the
*GML Starter Set Reference* SH20-9187-06, the *GML Application Guide*
G544-3305-00, the *Diagnosis Guide* and *About DCF*. Their PDFs are in the
package, so the manuals are here; the text extraction of those five produced
nothing, which is a thing to fix with OCR rather than a gap in the holdings.
The syntax diagrams come out as box-drawing rubble even in the ten that
extracted, so a diagram is read in the PDF, never from the text.

`Documents\DCF\` holds four older PDFs besides, and two of them exist
nowhere else on this machine: the 1978 *User's Guide* SH20-9161-0, of which
the package has no level at all, and the *GML Implementation Guide*
SH35-0050-2.

**The name is `PSCRIPT`**, Shmuel's own suggestion, made when the question was
how to avoid colliding with util-linux's `script` on a POSIX system. It is not
a DCF command name: `PSCRIPT` appears nowhere in the 414 manuals held as text
in the catalogue, nor in the four PDFs, so nothing is being taken over; it is a free name that says what the program is.

**What compatibility means** (his correction, 28 December 2026: "the
compatibility is in the control words, not the command syntax"). The documents
are the constraint: control words, tags, symbols and macros behave as the
original's do. How a user starts the program is ours to choose, so the syntax
below is designed for the platforms this runs on, and the original's option
names are kept where they name the same thing.

## 1. What the command is

A wrapper: it turns words into settings, calls the formatter, and turns the
result into messages and an exit status. Everything else is in packages
another program can call, since an editor's FORMAT line command, a test
program and a later dialog must format documents without starting a process
(framework.md section 8).

    procedure PScript;                       --  parse, run, report, exit
    package Formatter is
       function Run (Of_Run : Settings; Within : Environment) return Outcome;
    end Formatter;

`Environment` is a second argument because the command is not the only caller
and the caller's surroundings are not global: where messages go, which
libraries are searched and what the current library is differ between a shell
invocation and an editor's FORMAT, and a package that read them from the
process could not be called twice in one program with different answers. The
original makes the same separation in its own terms, and section 4.2 says how.

## 2. Names: several name spaces, each with its own resolution

The first draft invented one library list for everything. The original has
**one name space per kind of thing**, each with its own command option, and
each separately resolvable -- which is the design, because a macro library is
not a text library and a reader of the specification must not have to guess
which one a name is in.

| What is named | Option | TSO ddname | Resolved how |
|---|---|---|---|
| the primary input | the operand | -- (or itself, with `SORCDD`) | a data set name, or a ddname when `SORCDD` is given; `NOSORCDD` says it is a data set name |
| imbedded and appended files | `SEARCH` | `TEXTLIB` | searched for in the library given; in CMS the option gives the *filetype* used for imbeds, appends and `.DD` files, and `SEARCH(=)` means the primary input's own |
| symbols and macros | `LIB` | `SCRPTLIB` | searched only when the document asks, in the order given, and cached (section 2.2) |
| the profile | `PROFILE` | `SCRPTPRO` | a file imbedded before the primary input; `NOPROF` says there is none |
| segments | `SEGLIB` | `SCRPTSEG` | `NOSEGLIB` ignores it |
| fonts | `FONTLIB` | `SCRPTFNT` | |
| spelling and hyphenation | `TLIB` | -- | with `SPELLCHK`, which enables `.SV` |
| the output file | `FILE` | `SCRPTFIL` | |

Two things in that table are design, not trivia.

**Every one of these may be supplied outside the command.** "TSO ddnames are
provided as an alternative to using the LIB, SEARCH, SEGLIB, FONTLIB, PROFILE,
and FILE command options" (SH35-0070-07, "Command Options and TSO DDNAMES").
So the original already has a second channel, bound before the program starts.
**That channel is what `Environment` is in section 1**, and the mapping is
exact: a caller -- a shell by environment variable, an editor by the handle it
already holds, the test suite by a value it builds -- binds a role before the
run, and the command line overrides it. One mechanism, with an original behind
it, rather than an invention.

**A role is a type, not a name.** `Library_Role` is `(Text, Macros, Segments,
Fonts, Dictionaries, Devices, Profile, Output)`, and the run holds a chain per
role. All of them exist from the start, including the ones nothing uses yet:
the alternative is to add a role later, which means finding every place that
assumed there were five and teaching it there are six -- the bardak rule 12
exists to prevent. A role whose chain is empty costs an empty chain, and a
reference to it refuses with the role's name, which is a better error than
"library not found".
This project's `Concatenations` is what a chain is, so the original's limits
-- eight libraries in CMS, one in TSO "although multiple libraries may be
concatenated by preallocating a DDname of SCRPTLIB" -- are not reproduced: any
role takes a chain of any length, of any mixture of formats, and a name found
in more than one part is shadowed and said to be.

### 2.1 Imbedded files: an internal name, mapped or derived

`.IM filename` and `.AP filename` take **neither a data set name nor a
ddname**. The name is "an internal SCRIPT/VS name for the file to be read",
one to eight characters, and the real file comes from `.DD` [Define Data
File-id], or failing that from a derivation rule belonging to the system -- in
CMS the file of that filename with the filetype `SEARCH` gave, in TSO
`userid.filename.TEXT` -- and in TSO an imbed whose file-id "is not the real
name of a member of" the data set the command named is what `.DD` and the
`SEARCH` library are for (SH20-9161-0, chapter 10; SH35-0070-07, `SEARCH`).

So the design is a resolver, and its steps are the original's:

| Step | What happens |
|---|---|
| 1 | the document's own `.DD` table, which it may add to at any point |
| 2 | the `Text` chain, searched in order |
| 3 | the convention's derivation rule |
| 4 | failing all three, a diagnostic naming the internal name, each step tried, and the real name each produced |

**`.DD` is the document's state, so it is per run**, and on every pass it
starts again from what the command gave: a document that defines a file-id
conditionally must behave the same way on each pass (section 3).

Where the document is a file rather than a member, the directory it sits in is
the first part of the `Text` chain: a directory with no entry file is one of
this project's library formats (pds/FORMATS.md section 2), so that is the
model's own answer, not a convenience invented here.

### 2.2 What `.DD` binds a name to, and what `names=` therefore is

Read in SH35-0070-07 (".DD [Define Data File-Id] in the CMS Environment" and
"... in the MVS/TSO Environment"), and it settles what the earlier drafts left
open. `.DD` does not map a name to a string. It **binds a file-id to one of
three kinds of referent**, and which kinds exist is what the environments
differ in:

| The original | What is bound | Ours |
|---|---|---|
| `.DD file-id [LIB] memname`, and `LIB` **is the default**, needed only "when the file-id and memname are different" | a member of the library the `SEARCH` option gave | a member of the `Text` chain |
| `.DD file-id DD ddname`, the ddname "defined to MVS either by a user-supplied JCL DD card or by the TSO ALLOCATE command" | something bound outside the program | a handle the `Environment` carries |
| `.DD file-id DSN dsname [CATALOG] [DELETE]`, partially or fully qualified; a fully qualified name "must be entered in uppercase and enclosed in single quotation marks", and a partitioned one "must include the member name" | a data set named outright | a source named outright |
| in CMS, `.DD file-id [LIB] (filename filetype filemode)`, the filetype defaulting to `SEARCH`'s and then to `SCRIPT`, the filemode to `*`; `LIB` accepted and ignored "for compatibility purposes" | a file, with defaults filled in | a source, with defaults filled in |

So `Binding` is a variant -- `In_Chain (Member_Name)`, `Bound (Handle)`,
`Named (Source)` -- and not a string. That is the whole answer to "dn or dsn":
the original is all three, chosen per `.DD`, defaulting to the first.

**It leaves `names=` a smaller and clearer job**: not "how is a name
resolved", but **what fills in what a binding leaves out** -- which is exactly
what the original's environments differ in. `Name_Convention` stays a class
with three subclasses, and each answers three questions, no more:

| Question | `Native` | `CMS_Like` | `TSO_Like` |
|---|---|---|---|
| with no `.DD` at all, what is `FOO`? | the member `FOO` of the `Text` chain, then `FOO` in the directory the document came from | `FOO`, filetype from `SEARCH` else `SCRIPT`, filemode `*` | `userid.FOO.TEXT`, or the member `FOO` of the data set the command named |
| what does a partial name take from its surroundings? | the chain, in order | those filetype and filemode defaults | TSO qualification |
| what makes a name literal instead of resolved? | quoting it | a filemode given explicitly | quoting it, as the original's fully qualified form requires |

The quoting rule is the original's own and is kept: a user who writes a thing's
full name means that thing.

**Redefining a file-id that is in use is an error, and one already read is
closed first.** The original: if the file-id "corresponds to a data set
previously read and terminated by a .EF [End of File] control word, that
original data set is closed before the redefinition is made. If the file-id
corresponds to a data set that is currently active, an error occurs." That is
a rule about the input stack (section 6), it is testable, and it is in the
design: a `.DD` for a file-id on the stack is refused, naming the file-id, the
source and the line that opened it.

### 2.3 The program's own streams are file-ids too

The part of `.DD` no earlier draft of this file had at all. SCRIPT/VS "has a
number of internally defined file-ids that can be redefined by the .DD control
word": `DSMTERMI` (terminal input), `DSMTERMO` (terminal output), `DSMUTMSG`
(the message file), `DSMUTTOC` (the table of contents), `DSMUTWTF` (the `.WF`
file) and `DSMUTCTF`. "For example, if the file-id DSMTERMI is associated with
a data set, then whenever a .RV, .RD, or .TE control word is processed, the
data is read from the specified data set."

So **a document can redirect the program's own streams** -- the same mechanism
the command's `out=` and `messages=` use from above. The design therefore has
one set of named streams, reachable from either end:

| Stream | What reads or writes it | From the command |
|---|---|---|
| `input` | `.RV`, `.RD`, `.TE` | `answers=` |
| `output` | the renderer | `out=` |
| `messages` | the message log | `messages=` |
| `contents` | the table of contents | `contents=` |
| `written` | `.WF` | `written=` |

Two rulings follow, and the original has both. Whether a document may point a
stream at an ordinary file at all is the command's decision, not the
document's -- `DDUT` and `NODDUT` exist for exactly that, "DDUT: Enable
SCRIPT/VS Utility File Redefinition" -- so ours is `redirect=yes|no`, default
**no**, the refusal naming the stream and the control word. And a diagnostic
about a redirection can never be written to the stream being redirected: it
goes to the command's own sink.

### 2.4 Symbols and macros: a search the document asks for, and a cache

`LIB` "specifies which libraries SCRIPT/VS is allowed to search for a
definition of the symbols and macros not defined within the input file", and
three things about it are semantics rather than implementation:

  * the search happens only when the document has said so -- `.LY ON`, `.LY
    SYM`, `.LY MAC`, or a definition made with the `LIB` parameter -- so
    searching is the document's decision, not the command's;
  * the libraries are searched **in the order given**, until the name is
    found;
  * a definition found is **moved into the symbol table**, "so that a second
    occurrence doesn't require a library search" (SH20-9161-0, chapter 2).

The cache is observable and so it is in the design, not left to an
implementation: a library changed while a long format runs cannot change a
definition already used, and two uses of one macro in a run are the same
macro. The run holds `Definitions`, with the `Macros` chain behind it, and
`trace=symbols` says for each definition which part it came from and whether
it was already held.

## 3. Passes

Release 4.0 has both options, and they settle what the first draft guessed:

  * `FPASSES(n)` -- n formatting passes. "These passes process all control
    words, but output occurs only after the last pass."
  * `TWOPASS` -- the same as `FPASSES(2)`.
  * They are mutually exclusive, and **the last one specified takes effect**.
  * With neither, "SCRIPT/VS formats and prints everything in one pass".
  * "The IBM-supplied maximum number of passes is 4, unless changed at
    installation time."
  * **The document can see the pass count**: `&$PSNO` "indicates the number of
    formatting passes specified", `&$PASS` "the number of the current
    formatting pass".
  * The manual's own guidance: use `FPASSES` "if page number references are
    not resolved correctly after formatting the document with TWOPASS".

`&$PSNO` is the decisive one, and it kills `passes=settle` as a default. A
document may branch on how many passes there will be; if the number is "as
many as it takes", `&$PSNO` has no answer at the start of pass one, and a
document that reads it gets either a lie or an error. So:

| Setting | Meaning | `&$PSNO` |
|---|---|---|
| `passes=1` (default) | format and write in one pass, as the original with neither option | 1 |
| `passes=N` | N passes, output after the last | N |
| `passes=settle` | repeat until a pass changes no forward reference's value, then one more, which writes; stop at `passes-limit=` | `0` while settling, then the real count on the writing pass |

`settle` stays, because the original's own advice -- try `TWOPASS`, and if the
references are still wrong try more -- is a user doing by hand what a program
can do. It is not the default, and a document that will not settle stops at
the limit **and the message names the reference that oscillated**.
`passes-limit=` defaults to 4, the original's own maximum, and is a setting
because the original's is settable too.

**And `&$PSNO` answers `0` while settling.** The earlier draft said it would
answer the limit; that was wrong, and in the way that matters: a document
which sizes something by `&$PSNO`, or writes "page n of &$PSNO passes", would
be told a number that is not the number of passes but a bound nobody intends
to reach. `0` is not a count, so a document that tests `&$PSNO` for a count
gets an answer that cannot be mistaken for one, and a document may test for
`0` to mean "running until it settles". On the writing pass -- which is known
to be the last when it starts -- `&$PSNO` and `&$PASS` both carry the real
number, so a document that prints the count in a trailer prints a true one.
The rule is stated in the dialect's own documentation, because it is visible
to documents and so it is part of the language this implementation offers,
not an internal matter.

`passes=settle` is therefore refused with `names=cms` or `names=tso`: those
conventions exist to process documents written for those shops, and such a
document may read `&$PSNO` expecting the original's semantics. Under
`names=native` the document was written for this program and the rule above
is documented for it.

**The error policy and the pass count are one decision.** The original couples
them -- without `CONTINUE` the second pass does not begin unless the first was
clean (SH20-9161-0, chapter 2) -- and even with `CONTINUE` "SCRIPT/VS stops
processing if a severe or terminal error is encountered". So `continue=yes`
means *after an error that is not severe*, and severity is a property of the
message, not of the option.

**What a pass may do.** Here the design must go past the original, whose
answer is environment-dependent where ours cannot be: `.SY` is passed to CMS
as it is met, while "For TSO, the line is held until the end of SCRIPT/VS
processing". With n passes, a side effect met on each pass would happen n
times. The rule: **a side effect happens once, on the writing pass.** `.SY`
and `.WF` met earlier are recorded with their source and line and performed
when the writing pass reaches them; `trace=io` says what was deferred.
Otherwise the pass count would be visible in what the document does to the
world, which is the worst kind of astonishment (framework.md section 8, rule
0d). `.SY` is off unless turned on -- the original has `SYON` and `SYOFF` for
exactly this -- and a document can never turn it on.

## 4. Where a setting comes from

The original has three channels: the command line, an options file (`OPTIONS`,
"a file that contains additional options", whose options "are in addition to
options you specify with the SCRIPT command and with other options files", so
they nest), and the pre-allocated ddnames of section 2. Ours has four, the
first being a documented default:

| Channel | Ours |
|---|---|
| default | documented per option |
| bound before the run | `Environment`, from `ZOSCLONES_PSCRIPT_<option>` when the caller is a shell |
| an options file | `options=<source>`, additive, and an options file may name another |
| the command line | last |

**Within a channel, the last value given wins**, which is the original's rule
for its mutually exclusive options: "no error results, although one option can
cancel the effect of another". Between channels, the later channel wins.

Every option may come from any channel except three, and the exceptions are
named rather than discovered: `options=` cannot come from the options file it
names (a cycle is refused, naming the file); `profile=` cannot come from the
profile; `syscmd` is never settable by a document. Each setting records which
channel set it, so a diagnostic can say `device=1403, from
ZOSCLONES_PSCRIPT_DEVICE`.

**Options the command does not know are not errors.** The original: "additional
options can be defined as needed by prefixing the new option with the
character @", kept with their suboptions and readable by the document through
`.GS`. Ours keeps that, spelled `@name=value`: unknown `@` options go into the
run's settings for the document to read, and anything else unknown is refused
with the name and the channel it came from. That is how a dialect or a shop
adds an option without a change to this command.

## 5. Options

| Ours | The original's | Default | Note |
|---|---|---|---|
| `libraries.text=`, `.macros=`, `.segments=`, `.fonts=`, `.dictionaries=`, `.devices=` | `SEARCH`, `LIB`, `SEGLIB`, `FONTLIB`, `TLIB`, -- | the document's own library for `text`, else none | one chain per role, section 2 |
| `profile=`, `noprofile` | `PROFILE`, `NOPROF` | the dialect's standard profile | |
| `names=` | -- | `native` | which derivation rule, section 2.1 |
| `input-is-handle` | `SORCDD`, `NOSORCDD` | off | the operand names something the environment bound, not a path |
| `dialect=` | -- | **required** | never guessed |
| `passes=`, `passes-limit=` | `FPASSES`, `TWOPASS` | 1, 4 | section 3 |
| `continue=` | `CONTINUE`, `NOCONT` | `no` | severity is the message's, section 3 |
| `device=` | `DEVICE` | `text` | a logical device, as the original's is: [device-description.md](device-description.md) |
| `format=` | `PSOUT`, `CTF` in their way | `text` | which renderer |
| `out=`, `messages=` | `FILE`, `PRINT`, `TERM`, `MESSAGE` | standard output, standard error | separate |
| `answers=`, `contents=`, `written=` | the `DSMTERMI`, `DSMUTTOC` and `DSMUTWTF` file-ids | the terminal; none; none | the named streams of section 2.3, settable from either end |
| `redirect=` | `DDUT`, `NODDUT` | **no** | whether the document may point a stream at a file of its own choosing, section 2.3 |
| `pages=` | `PAGE` | all | selective output |
| `index` | `INDEX` | off | enables `.PI` |
| `spellcheck` | `SPELLCHK` | off | enables `.SV` |
| `sysvar.<name>=` | `SYSVAR` | unset | one system variable |
| `syscmd` | `SYON`, `SYOFF` | **off** | section 3 |
| `options=` | `OPTIONS` | none | additive, section 4 |
| `@<name>=` | `@user-option` | -- | kept for the document, section 4 |
| `normalize=` | -- | `none` | never silent: it can change pointed Hebrew |
| `input-codepage=`, `output-codepage=` | -- | the member's own; UTF-8 | chosen independently |
| `imbed-depth=` | -- | 8 | the original's nesting limit |
| `quiet` | `QUIET` | off | suppress the identifying message |
| `trace=` | `NUMBER` in part | `off` | `macros`, `symbols`, `io`, `all` |
| `version`, `help` | `OPTIONS` display | -- | `version` prints the Unicode version too |

Syntax is `name=value`, as `pdsutil`'s is, with a plain `name` where the value
is a yes. The original's `(` form is not adopted: compatibility is in the
control words, and an invocation is not a document. A shop with JCL to convert
is better served by a converter it can read than by a parser that quietly
accepts two languages.

Not carried over, and why: `BIND`, `CHARS`, `DEST`, `SEPMASTR`, `STOP`,
`NOWAIT`, `UPCASE` and `NOSPIE` describe 3800-era printing and MVS mechanics
that have no counterpart here; `UNFORMAT` is `.LT`-like behaviour better had
from a control word. Each is listed so that a reader of the original's option
list can see it was considered rather than missed.

## 6. What a run owns

| Owned by | What | Why |
|---|---|---|
| the command | the words it was given, and the exit status | nothing else is its business |
| `Settings` | one value per option, each with its channel | read-only once the run starts: a document must not move the output |
| `Environment` | the chain per role, the current library, the message sink | bound before the run, as the original's ddnames are |
| the run | the symbol table, `Definitions`, the `.DD` table, the input stack, the deferred side effects, the message log | per run, reset between runs, never package-level |
| the pass | the forward-reference values it learned, `&$PASS`, and whether it wrote | the only thing one pass hands the next |
| the document model | the units and the tag record (document-processor.md section 4) | the formatter's |

**The input stack** holds the open sources, each with its source, its line and
the tag open at that line: a stack, because an imbed returns and an append
does not -- an appended file "replaces the appending file as the current input
file". The original limits nesting to eight; ours does too, by a setting
rather than a constant, because a cycle of imbeds must end in a diagnostic
naming the cycle and not in a stack overflow.

**Nothing in a run is a global variable.** Two formats in one program, an
editor formatting two documents in two windows, and a test suite running cases
in sequence are the same requirement, and it is cheaper to meet now than to
retrofit.

## 7. Messages, and what a message carries

The original's `MESSAGE` option is the model, and its default says what a
message is: "a short message that includes the message text and the line
number and text of the input last read when the error was detected". Its three
parameters each name something a user sometimes needs and usually does not --
`ID` adds the message identifier, `TRACE` lists "the sequence of imbedded
files, from the file that includes the next line after the error input line,
backward to the primary input file", and `DELAY` accumulates messages in the
`DSMUTMSG` file and appends them to the output instead of interleaving them.

Ours makes two of those three unconditional, because they cost nothing here
and withholding them is how a user ends up unable to find an error:

| Always | What |
|---|---|
| the identifier | every message has one, and it is printed. The original's `ID` is a parameter because a 3270 line is 80 columns wide; ours has no such excuse |
| where | the source, the line, and the column where a column means anything |
| the imbed chain | the stack from the failing line back to the primary input, printed **when the failing source is not the primary input** -- which is the original's `TRACE`, given when it tells the user something |
| what was open | the tag or macro open at that line, and the control word or tag that failed, in the form the user wrote rather than only what it expanded to |

| By setting | What |
|---|---|
| `messages=` | where they go, section 2.3 |
| `messages-when=interleaved\|appended` | the original's `DELAY`: appended is for a terminal that is also showing the document |
| `trace=` | the run's own doings, which is a different thing from a message about the document |

**Severity is the message's, not the option's.** The original: with `CONTINUE`,
processing goes on "unless a severe or terminal error is encountered". So each
message carries a severity, and the command's `continue=` decides only what
happens at the severities where there is a choice:

| Severity | Means | `continue=no` | `continue=yes` |
|---|---|---|---|
| `warning` | the document is odd but the output is what it asked for | goes on | goes on |
| `error` | the output is not what the document asked for | stops | goes on |
| `severe` | the formatter cannot do what was asked | stops | stops |
| `terminal` | the run cannot continue at all | stops | stops |

**The message channel is established before any other setting is
interpreted.** The original says so in its own way -- "The MESSAGE option
should always be specified before any other command option" -- and the reason
is plain: a complaint about option two has nowhere to go if option five says
where messages live. So the command reads `messages=` and
`messages-when=` out of every channel first, settles them, and only then
interprets the rest; a bad `messages=` is reported on the default sink, which
is the one case where a diagnostic must not trust the settings.

## 8. Exit status

| Exit | Meaning |
|---|---|
| 0 | formatted; nothing above a warning |
| 1 | formatted, with errors; the output was written and the messages say what was wrong |
| 2 | not formatted: the document, a library, a device description or an option was wrong |
| 3 | not formatted: the program could not do what it was asked -- out of space, a source that vanished, an internal check |

The status is never the whole report: it says which of four things happened
and the messages say what. A caller that is not a shell -- an editor, the test
suite -- gets the `Outcome`, which carries the counts by severity, the passes
run and whether output was written, and never has to parse a number.

## 9. Classes

| Abstract | Subclasses | Why abstract |
|---|---|---|
| `Name_Convention` | `Native`, `CMS_Like`, `TSO_Like` | the derivation rules are behaviour, section 2.1 |
| `Renderer` | `Text`, `PDF`, `DocBook`, `Markdown` | one output format each |
| `Device` | `Line_Printer`, `Terminal`, `Page`, `None` | the original's own three classes of logical device are line, PostScript and page |
| `Message_Sink` | `Console`, `File`, `Both`, `Collecting` | the test suite needs the last |
| `Dialect` | `DCF4`, `GML`, `BookMaster`, `Waterloo` | dialects differ in behaviour, not only in vocabulary |
| `Source`, `Library` | exist | `Sources`, `Libraries` |

`Binding` (section 2.2) is a variant type and not a class hierarchy: the three
kinds are what a file-id may point at, they are closed, and every one of them
ends in a `Source`, so a case statement in one place is clearer than three
subclasses that each answer the same question.

`Symbols`, `Definitions`, `Input`, `Passes`, `Deferred` and `Messages` are not
classes: one of each per run, nothing varying by kind. They are types with
state, created per run.

`Library_Role` is an enumeration and the chains are an array over it, so that
adding a role is one line and no new mechanism (section 2).

## 10. Still open

Each of these is a ruling that needs something not yet designed, not a
question being deferred.

1. Whether a document's `.CD` columns or a page device's `columns` wins when
   they disagree -- [device-description.md](device-description.md) section 7,
   where it belongs, since it is about the device.
2. How the deferred side effects of section 3 interact with `.WF` to a source
   the document later reads back. Nothing in the original forbids it, and the
   answer wants the workspace comparison of framework.md section 4.2 first.
3. Whether `trace=io` should report deferred side effects at the point they
   were met, the point they were performed, or both. Both costs two lines a
   side effect and is probably right; it waits on seeing one run.
