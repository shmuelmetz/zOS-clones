# The SCRIPT command

What the command has to decide, and what those decisions cost: how a name
becomes a source, how many passes a document takes and what may happen on
each, and who owns the state of a run.

Drafted by Claude (Opus 5) for the zOS-clones project, 28 December 2026, at
Shmuel's request ("design the script command; environment variables,
parameters, data structures, classes"), and rewritten the same day after his
"there's no design here, only trivialities". The first draft was option
plumbing -- a table of switches, a naming question and an
environment-variable prefix -- with every question that has consequences
either left out or invented.

**Sources.** The *Document Composition Facility: User's Guide*, SH20-9161-0
(July 1978), is on disk and was read for this draft; chapter 2, "Using the
SCRIPT Command", and chapter 10, "Combining SCRIPT/VS Files", are the
authority for everything said here about the original. That is Release 1, and
**the project targets SCRIPT/VS Release 4** (SH35-0070-07,
document-processor.md section 2), which is not on disk -- so each place where
Release 4 may differ says so. Nothing is cited from a manual that has not been
read.

**What compatibility means** (Shmuel, 28 December 2026: "the compatibility is
in the control words, not the command syntax"). The documents are the
constraint: control words, tags, symbols and macros must behave as the
original's do. How a user starts the program is ours to choose. So the syntax
below is designed for the platforms this runs on, and the original's option
names are kept only where they name the same thing, as a courtesy to the
people who know them.

## 1. What the command is

A wrapper: it turns words into settings, calls the formatter, and turns the
result into messages and an exit status. Everything else is in packages that
another program can call, since an editor's FORMAT line command, a test
program and a later dialog must format documents without starting a process
(framework.md section 8).

    procedure Script;                        --  parse, run, report, exit
    package Formatter is
       function Run (Of_Run : Settings; Within : Environment) return Outcome;
    end Formatter;

`Environment` is a second argument because the command is not the only caller
and the caller's surroundings are not global. Where messages go, which
libraries are searched and what the current library is differ between a shell
invocation and an editor's FORMAT line command, and a package that read them
from the process could not be called twice in one program with different
answers.

The command is **`script`** -- his word for it, and the name the shops know.
On a POSIX system util-linux's `script` holds that name; that is a matter of
installation, and BUILD.md will say how to see which one is in front
(`command -v script`).

**`PSCRIPT`** is not in any of the four DCF manuals on disk, and a web search
turned up nothing. If it is a command at a shop Shmuel knows -- a print-side
front end to SCRIPT, by the look of the name -- then what it does and what it
takes belongs in this section, and a name in use beats a name chosen.

## 2. Names: three name spaces, resolved three ways

The command's first real decision, and the one the first draft got wrong by
inventing a single library list for everything. The original has **three
distinct name spaces**, resolved differently because they are for different
things.

### 2.1 Input files: an internal name, mapped or derived

`.IM filename` and `.AP filename` take **neither a data set name nor a
ddname**. The name is "an internal SCRIPT/VS name for the file to be read",
one to eight characters, and the real file is established in one of two ways
(User's Guide, chapter 10, "Naming the File To Be Imbedded or Appended"):

  * `.DD` [Define Data File-id] associates the internal name with a real name;
  * failing that, the real name is derived by a rule belonging to the system:
    in CMS, the file of that filename with filetype SCRIPT; in TSO,
    `userid.filename.TEXT`. And under TSO `.DD` is the control word to use
    "when the imbedded or appended file is not a member of the partitioned
    data set (PDS) named in the SCRIPT command" -- so an imbed's ordinary case
    there is **a member of the library the command itself named**.

That is a resolver, not a search path:

| Step | What happens |
|---|---|
| 1 | the document's own `.DD` table, which it may add to at any point |
| 2 | failing that, the convention's derivation rule |
| 3 | failing that, a diagnostic naming the internal name, the rule tried, and the real name that rule produced |

Three consequences, and they are the design:

**A derivation rule is a class, not a switch.** `Name_Convention` is abstract
with a subclass per convention -- `Native` (the library the command named,
then the directory the document came from), `CMS_Like` (filetype SCRIPT),
`TSO_Like` (`userid.name.TEXT`) -- because the rules are behaviour, not
strings, and a document written for one shop should be processable here by
saying which shop it was written for. The option is `names=native|cms|tso`,
and `native` is the default, this program being neither CMS nor TSO.

**`.DD` is the document's state, so it is per run.** It is read, added to and
consulted while formatting, and on a second pass it starts again from what the
command gave: a document that defines a file-id conditionally must behave the
same way on both passes (section 3).

**The library the command named is the default source of imbeds**, which is
what makes a document portable between shops at all. The run therefore keeps a
*current library* -- the one the primary input came from -- and `Native` asks
it first. Where the document is a file rather than a member, the directory it
sits in is that library: a directory with no entry file is one of this
project's library formats (pds/FORMATS.md section 2), so this is the model's
own answer rather than a convenience invented here.

### 2.2 Symbol and macro libraries: a search, and a cache

`LIB` is for **symbols and macros only** (User's Guide, chapter 2, "LIB:
Specify Symbol and Macro Libraries"), and what it does settles three things:

  * a library is searched only when the document has said so -- `.LY ON`,
    `.LY SYM`, `.LY MAC`, or a definition made with the `LIB` parameter -- so
    searching is a document's decision, not the command's;
  * the libraries are searched **in the order given**, until the name is
    found;
  * a definition found is **moved into the symbol table**, "so that a second
    occurrence doesn't require a library search".

That cache is not an optimization to add later: it is the original's own
semantics and it is observable. A library changed while a long format runs
cannot change a definition already used, and two uses of one macro in a run
are the same macro. So the run holds `Definitions`, with the library chain
behind it, and `trace=symbols` says for each definition which library it came
from and whether it was already cached.

CMS takes up to eight libraries and TSO one, "although multiple libraries may
be concatenated by preallocating a DDname of SCRPTLIB". **That is a
concatenation of libraries**, which this project has: so `libraries=` is one
chain, of any mixture of formats, and the eight-and-one limits are not
reproduced. The chain's own rules then apply -- the first part holding a name
wins, and a name in more than one part is shadowed and said to be.

### 2.3 Written files

`.WF` writes a file and `out=` says where the formatted document goes. Both
are side effects, which is section 3's subject. What belongs here is only that
an output name is resolved by the same `Name_Convention` as an input name, so
that a document moved between shops writes where it reads.

## 3. Passes: what the original does, and what a pass may do

The original's option is **`TWOPASS`** (User's Guide, chapter 2): the input is
processed twice, "Both passes process all control words, but output occurs
only on the second pass", and without it everything is formatted and output in
one pass. It exists because a value may be wanted before it is set -- a page
number in a table of contents is the manual's own example. The project's
specification lists an `FPASSES` option (document-processor.md section 2),
which is not in the 1978 manual; whether Release 4 generalized `TWOPASS` to a
count is to be checked, and what follows is written so that either is a
setting rather than a shape.

**`passes=auto` was mine, and is withdrawn.** "Runs until the references
settle" says nothing: not what settles, not what a reference is, not what
happens when two passes disagree for ever. The replacement has a definition.

| Setting | What it means |
|---|---|
| `passes=1` | format and write in one pass, as the original without `TWOPASS` |
| `passes=2` | the original's `TWOPASS`: collect on the first, write on the second |
| `passes=N` | N passes, the last one writing |
| `passes=settle` | repeat until a pass produces **no change in any forward reference's value** from the pass before, then run one more, which writes; stop at `passes-limit=` (default 10) and say so |

`settle` is defined in terms of the one thing a pass legitimately learns: the
value of a forward reference -- a page number, a figure number, the page a head
level fell on. The pass state holds those and nothing else, so "settled" is a
comparison of two tables and not a judgement. A document that will not settle
-- a reference whose value changes its own length, and so the page it falls on
-- stops at the limit **and the message names the reference that oscillated**,
because that is the document's bug and the user needs to know which one.

**The error policy and the pass count are one decision.** The original couples
them: "If you process a document with TWOPASS and without CONTINUE, the second
pass will not begin unless the first pass is completed with no errors."

| `continue=` | Within a pass | Between passes |
|---|---|---|
| `no` (default) | stop at the first error | no later pass runs |
| `yes` | carry on after an error that is not fatal | later passes run, and the messages say what was wrong on each |

**What a pass may do.** Here the design must go past the original, whose
answer is environment-dependent where ours cannot be: `.SY` passes a command
line to the system, and in CMS "SCRIPT/VS passes a line to CMS for processing"
as it is met, while "For TSO, the line is held until the end of SCRIPT/VS
processing" (User's Guide, chapter 21 on `.SY`). A side effect met on every
pass would otherwise happen twice.

The rule, and it is a rule rather than an option: **a side effect happens
once, on the writing pass.** `.SY` and `.WF` met on a collecting pass are
recorded with their source and line and performed when the writing pass
reaches them; `trace=io` says what was deferred. Performing them as met would
make the number of passes visible in what the document does to the world,
which is the worst kind of astonishment (framework.md section 8, rule 0d).
`.SY` stays off unless the user turns it on, and a document can never turn it
on.

## 4. What a run owns

| Owned by | What | Why there |
|---|---|---|
| the command | the words it was given, and the exit status | nothing else is its business |
| `Settings` | one value per option, each with where it came from | read-only once the run starts: a document must not be able to move the output |
| `Environment` | the current library, the message sink, the library chain | passed in, not read from the process, so one program may format twice with different surroundings |
| the run | the symbol table, `Definitions`, the `.DD` table, the input stack, the deferred side effects, the message log | per run, reset between runs, never package-level |
| the pass | the forward-reference values it learned, and whether it wrote | the only thing one pass hands the next |
| the document model | the units and the tag record (document-processor.md section 4) | the formatter's, not the command's |

**The input stack** holds the open sources, each with its source, its line and
the tag open at that line. A stack, because an imbed returns and an append
does not (chapter 10: an appended file "replaces the appending file as the
current input file"). The original limits nesting to eight; ours limits it
too, because a cycle of imbeds must end in a diagnostic naming the cycle
rather than in a stack overflow -- and it is a setting (`imbed-depth=`,
default 8, as the original) rather than a constant.

**Nothing in a run is a global variable.** Two formats in one program, an
editor formatting two documents in two windows, and a test suite running cases
in sequence are the same requirement, and it is cheaper to meet now than to
retrofit (framework.md section 8, rule 12).

## 5. Settings

Where a setting may come from, in order of increasing precedence: a documented
default; an environment variable, `ZOSCLONES_SCRIPT_<option>`, the project's
own prefix, with no path of anybody's compiled in; the profile; the command
line. Every option may come from any of them except three, and the exceptions
are named rather than discovered: `profile=` cannot come from the profile;
`libraries=` may be added to by the profile but not moved; `syscmd` is never
settable by a document. Each setting records which of the four set it, so that
a diagnostic can say `device=1403, from ZOSCLONES_SCRIPT_DEVICE`.

| Option | The original's | Default | Note |
|---|---|---|---|
| `profile=` | `PROFILE` | the dialect's standard profile | a source read before the document |
| `libraries=` | `LIB`, `SEARCH` | none | one concatenation, section 2.2 |
| `names=` | -- | `native` | which derivation rule, section 2.1 |
| `dialect=` | -- | **required** | never guessed |
| `passes=`, `passes-limit=` | `TWOPASS` | `settle`, 10 | section 3 |
| `continue=` | `CONTINUE` | `no` | coupled to passes, section 3 |
| `device=` | `DEVICE` | `text` | what the output is formatted for |
| `format=` | -- | `text` | which renderer |
| `out=`, `messages=` | `PRINT`, `MESSAGE` | standard output, standard error | separate, so output may be a file and messages a terminal |
| `sysvar.<name>=` | `SYSVAR` | unset | one system variable |
| `syscmd` | -- | **off** | section 3; a flag, because there are two states and `syscmd=maybe` should not be sayable |
| `normalize=` | -- | `none` | never silent: it can change pointed Hebrew |
| `input-codepage=`, `output-codepage=` | -- | the member's own; UTF-8 | chosen independently |
| `imbed-depth=` | -- | 8 | section 4 |
| `trace=` | -- | `off` | `macros`, `symbols`, `io`, `all` |
| `version`, `help` | -- | -- | `version` prints the Unicode version too |

Syntax is `name=value`, as `pdsutil`'s is, and a plain `name` where the value
is a yes. The original's `(` form is **not** adopted: compatibility is in the
control words, and an invocation is not a document. A shop with JCL to convert
is better served by a converter it can read than by a parser that quietly
accepts two languages.

A list -- of libraries -- uses the platform's own separator, which the
operating-system layer answers (framework.md section 5.1); nothing above that
layer asks what system it is on.

## 6. Classes

| Abstract | Subclasses | Why it is abstract |
|---|---|---|
| `Name_Convention` | `Native`, `CMS_Like`, `TSO_Like` | the derivation rules are behaviour, section 2.1 |
| `Renderer` | `Text`, `PDF`, `DocBook`, `Markdown` | one output format each |
| `Device` | `Line_Printer`, `Terminal`, `Page`, `None` | what the medium can do, including whether it can reorder text |
| `Message_Sink` | `Console`, `File`, `Both`, `Collecting` | the test suite needs the last |
| `Dialect` | `DCF4`, `GML`, `BookMaster`, `Waterloo` | dialects differ in behaviour, not only in vocabulary |
| `Source`, `Library` | exist | `Sources`, `Libraries` |

`Symbols`, `Definitions`, `Input`, `Passes`, `Deferred` and `Messages` are
**not** classes: one of each per run, nothing varying by kind. They are types
with state, created per run.

## 7. Still to be checked, and where

1. Whether Release 4 generalized `TWOPASS` to a count (`FPASSES`), which
   decides only the default of `passes=`. SH35-0070-07 is not on disk.
2. `.DD`'s own parameters, which decide what `names=` must be able to express.
   Chapter 21 of the User's Guide is on disk and is the next thing to read.
3. Whether `SEARCH`, the batch form of `LIB`, differs from it in anything but
   availability.
4. `PSCRIPT`, section 1.
5. Whether a device description is a file the user may write. It should be,
   and it needs a specification of its own before it is written.
