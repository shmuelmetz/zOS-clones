# The PSCRIPT command

What the command has to decide, and what those decisions cost: which name
space a name belongs to and what resolves it, where a setting may come from,
how many passes a document takes and what may happen on each, and who owns the
state of a run.

Drafted by Claude (Opus 5) for the zOS-clones project, 28 December 2026, at
Shmuel's request ("design the script command; environment variables,
parameters, data structures, classes"), and twice rewritten the same day:
first after "there's no design here, only trivialities", when the draft was
option plumbing; then against the Release 4 reference, which he pointed out
was already on this machine.

**Sources, and they are Release 4.** The *SCRIPT/VS Language Reference*,
**SH35-0070-07**, the level this project targets, is on disk as extracted text
in the manuals catalogue (`%LOCALAPPDATA%\manuals\z_OS_V3R2.text\`), together
with the current *Text Programmer's Guide* SH35-0069-06 and thirteen more DCF
manuals -- fifteen in all, counted.

Of the four PDFs in `Documents\DCF\`, only one is superseded by the
catalogue: the *Text Programmer's Guide* SH35-0069-3, whose Release 4 level is
there. **The 1978 *User's Guide* SH20-9161-0, the *GML Implementation Guide*
SH35-0050-2 and the Release 2 *Program Summary* have no counterpart in the
catalogue at any level** -- the catalogue holds no DCF User's Guide at all --
so they are not merely old copies, and the User's Guide remains the only
source on disk for some of what is cited below. SH35-0070-07 was
read for this draft and is the authority for everything said here about the
original, except where the 1978 *User's Guide* SH20-9161-0 is named for
something Release 4 states more briefly. Nothing is cited from a manual that
has not been read.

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
Fonts, Dictionaries, Profile, Output)`, and the run holds a chain per role.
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

**A derivation rule is a class, not a switch**: `Name_Convention`, abstract,
with `Native`, `CMS_Like` (a filetype, and `=` meaning the primary input's)
and `TSO_Like` (`userid.name.TEXT`), because the rules are behaviour and a
document written for one shop should be processable here by saying which shop.

**`.DD` is the document's state, so it is per run**, and on every pass it
starts again from what the command gave: a document that defines a file-id
conditionally must behave the same way on each pass (section 3).

Where the document is a file rather than a member, the directory it sits in is
the first part of the `Text` chain: a directory with no entry file is one of
this project's library formats (pds/FORMATS.md section 2), so that is the
model's own answer, not a convenience invented here.

### 2.2 Symbols and macros: a search the document asks for, and a cache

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

Release 4 has both options, and they settle what the first draft guessed:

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
| `passes=settle` | repeat until a pass changes no forward reference's value, then one more, which writes; stop at `passes-limit=` | the limit, and the fact that it is the limit is documented |

`settle` stays, because the original's own advice -- try `TWOPASS`, and if the
references are still wrong try more -- is a user doing by hand what a program
can do. But it is not the default, it answers `&$PSNO` with the limit, and a
document that will not settle stops at the limit **and the message names the
reference that oscillated**. `passes-limit=` defaults to 4, the original's own
maximum, and is a setting because the original's is settable too.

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
| `libraries.text=`, `.macros=`, `.segments=`, `.fonts=`, `.dictionaries=` | `SEARCH`, `LIB`, `SEGLIB`, `FONTLIB`, `TLIB` | the document's own library for `text`, else none | one chain per role, section 2 |
| `profile=`, `noprofile` | `PROFILE`, `NOPROF` | the dialect's standard profile | |
| `names=` | -- | `native` | which derivation rule, section 2.1 |
| `input-is-handle` | `SORCDD`, `NOSORCDD` | off | the operand names something the environment bound, not a path |
| `dialect=` | -- | **required** | never guessed |
| `passes=`, `passes-limit=` | `FPASSES`, `TWOPASS` | 1, 4 | section 3 |
| `continue=` | `CONTINUE`, `NOCONT` | `no` | severity is the message's, section 3 |
| `device=` | `DEVICE` | `text` | a logical device, as the original's is |
| `format=` | `PSOUT`, `CTF` in their way | `text` | which renderer |
| `out=`, `messages=` | `FILE`, `PRINT`, `TERM`, `MESSAGE` | standard output, standard error | separate |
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
that have no counterpart here; `DDUT` and `NODDUT` are about redefining
SCRIPT/VS's own utility files; `UNFORMAT` is `.LT`-like behaviour better had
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

## 7. Classes

| Abstract | Subclasses | Why abstract |
|---|---|---|
| `Name_Convention` | `Native`, `CMS_Like`, `TSO_Like` | the derivation rules are behaviour, section 2.1 |
| `Renderer` | `Text`, `PDF`, `DocBook`, `Markdown` | one output format each |
| `Device` | `Line_Printer`, `Terminal`, `Page`, `None` | the original's own three classes of logical device are line, PostScript and page |
| `Message_Sink` | `Console`, `File`, `Both`, `Collecting` | the test suite needs the last |
| `Dialect` | `DCF4`, `GML`, `BookMaster`, `Waterloo` | dialects differ in behaviour, not only in vocabulary |
| `Source`, `Library` | exist | `Sources`, `Libraries` |

`Symbols`, `Definitions`, `Input`, `Passes`, `Deferred` and `Messages` are not
classes: one of each per run, nothing varying by kind. They are types with
state, created per run.

`Library_Role` is an enumeration and the chains are an array over it, so that
adding a role is one line and no new mechanism (section 2).

## 8. Still open

1. `.DD`'s own parameters, which decide what `names=` must express. The
   Release 4 reference has the control-word description; it is the next thing
   to read, and `names=` is provisional until then.
2. What `&$PSNO` should answer under `passes=settle`. The design says the
   limit; a document that sizes a table by it would be misled, and the
   alternative is to refuse `&$PSNO` under `settle` outright.
3. Whether the `Segments`, `Fonts` and `Dictionaries` roles are worth having
   before anything uses them. They are in the table because the original's
   name spaces are the design, but the chains for them may be empty for a long
   time.
4. Whether a device description is a file the user may write. It should be,
   and it needs a specification of its own.
