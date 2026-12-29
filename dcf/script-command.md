# The SCRIPT command

What a user runs to format a document, and what that command is made of:
where a setting may come from, what the parameters are, what data the run
holds and which of it is a class.

Drafted by Claude (Opus 5) for the zOS-clones project, 28 December 2026, at
Shmuel's request ("design the script command; environment variables,
parameters, data structures, classes"). Specification only; no code yet.

**Nothing here is quoted from a manual.** The original's option names that
appear below -- `PROFILE`, `SYSVAR`, `FPASSES`, `DEVICE` -- are the ones
[document-processor.md](document-processor.md) section 2 already lists. Their
exact spellings, abbreviations and semantics are to be checked against
SH35-0070-07 when a copy is in hand and ingested
([framework.md](../framework.md) section 8, rule 8, and the content rules in
PERSONAL-RULES.md). Where this design guesses, it says so.

## 1. What the command is, and what it is not

The command is a **wrapper**. Everything it does is in packages that another
program can call: a renderer, an editor's FORMAT line command, a test program
and a later ISPF dialog all format documents without starting a process. That
is framework.md section 8's rule on subroutines, and section 4.1's "plan
ahead": the shared piece is written with the first caller ready, not after the
second appears.

    procedure Script;                      --  the command: parse, run, exit
    package Formatter is                   --  the work
       function Run (Of_Run : Settings) return Outcome;
    end Formatter;

So the command's own work is exactly three things: turn words into
`Settings`, call `Formatter.Run`, and turn an `Outcome` into messages and an
exit status. No formatting decision is taken in it.

**The name is `script`** -- his word for it ("design the script command"), and
the name the shops know. It is what the command is called everywhere in this
specification and inside our own ISPF.

One practical matter follows, and it is a matter of installation rather than
of naming: util-linux's `script` records a terminal session, so on a POSIX
system the two are different programs competing for one name. The project
does not resolve that by renaming its own: it installs `script` where the
user's PATH decides, as any program with a common name is installed, and
BUILD.md will say so plainly with the one-line check (`command -v script`) a
user can run to see which he has in front. `dcfscript` is built as a second
name for anyone who wants both at once; nothing in the code or the
documentation calls the command by it.

## 2. Invocation

    script <document> [<option>...]

The **document operand** is a source, in the taxonomy of framework.md section
4.1: a member of a concatenation, or a stream. Both reach the formatter
through `Sources` as they stand, so

    script MYLIB(GUIDE)        a member of a library
    script GUIDE.SCRIPT        a file on its own
    script MYLIB(GUIDE) libraries=MYLIB:OTHER:macros.tar

are the same command with different sources. A member named with no library
is sought in the library concatenation (section 4), so `script GUIDE` works
where `libraries=` names where GUIDE lives.

**A file document has a library all the same: the directory it sits in.** A
stream has no members and is not a library (framework.md section 4.1), so a
file document would appear to leave `.IM` of an unqualified name nowhere to
look. But a directory with no entry file IS one of this project's library
formats (pds/FORMATS.md section 2) -- the files in it are its members -- so
the answer is already in the model rather than a convenience invented here:
the directory the document was found in is the first part of the
concatenation, and `libraries=` or the environment puts others after it. A
user who does not want it says so by naming the parts he does want. What this
gives up is noted in section 5 of pds/FORMATS.md: such a library keeps no
statistics, record format or code page, which for imbedded source matters only
where the imbed needs a code page of its own, and then the member must come
from a library that records one.

**Option syntax** is `name=value`, as `pdsutil`'s `--create` and
`--set-library` take `lrecl=80 maxgens=3`, and a plain `name` where the value
is a yes. One vocabulary across the project's commands, and no second parser
to learn.

The original's syntax is `SCRIPT dsname (options`, and JCL in the wild carries
it. The `(` form is accepted as an **alternative**, not as the model:
`script MYLIB(GUIDE) ( PROFILE(none) DEVICE(2741)`. Both forms are read with
one table, so an option exists once and is spelled two ways, never
implemented twice. This follows "compatibility is explicit, never
approximate" (document-processor.md section 2): an invocation a shop has in
its JCL is as much a thing that exists as a document is, and the cost of
taking it is one parser branch. Which option names that form takes, and which
abbreviations of them, is the manual's business and is section 9's item.

## 3. Where a setting comes from

Four places, and the later override the earlier:

1. a **built-in default**, documented for every option;
2. an **environment variable**, for what a site or a user sets once;
3. the **profile**, the document's own front matter of control words, which is
   the original's `PROFILE`;
4. the **command line**.

**Every option may come from any of them** -- that is the orthogonality rule
(section 8, rule 0c: any instance of foo with any instance of bar), and the
exceptions are named rather than left to be discovered:

| Option | Why it is not settable everywhere |
|---|---|
| `profile=` | names the profile, so it cannot come from it |
| `libraries=` | the profile is sought in the libraries, so a profile cannot change where it was found. It may ADD libraries, which take effect after it is read |
| `syscmd` | a document must not be able to turn on the running of system commands. Command line or environment only, and off unless turned on |

**A setting remembers where it came from.** `Settings` carries, beside each
value, which of the four set it, so that a diagnostic can say "`device=1403`,
from `ZOSCLONES_SCRIPT_DEVICE`" rather than leaving a user to wonder which of
his four places won. That is section 8, rule 8's identifying details applied
to configuration, and it costs one small record per option.

## 4. Environment variables

Named `ZOSCLONES_SCRIPT_<option>` -- the project's own prefix, as
`ZOSCLONES.` is the keyword vocabulary of pds/FORMATS.md -- so that nothing of
ours can collide with a variable of the user's. **No path of anybody's is
compiled in** (PERSONAL-RULES.md, "All tools use environment variables for
site-specific defaults").

| Variable | Sets | Default when unset |
|---|---|---|
| `ZOSCLONES_SCRIPT_LIBRARIES` | the library concatenation searched for the document, its imbeds and its macros | the document's own library; for a file document, the directory it sits in (section 2) |
| `ZOSCLONES_SCRIPT_PROFILE` | the profile to read before the document | the dialect's standard profile |
| `ZOSCLONES_SCRIPT_DIALECT` | which dialect to process | none: the dialect is explicit, never guessed (document-processor.md section 2) |
| `ZOSCLONES_SCRIPT_DEVICE` | the device description to format for | `text`, the format section 5 says to write first |
| `ZOSCLONES_SCRIPT_FORMAT` | the output format | `text` |
| `ZOSCLONES_SCRIPT_OUT` | where output goes | standard output |
| `ZOSCLONES_SCRIPT_MESSAGES` | where messages go | standard error |
| `ZOSCLONES_SCRIPT_INPUT_CODEPAGE` | the code page the source is read in | the member's own, where the library records one; else the service's default, which there is none of (codepage/README.md: no default, no substitution) |
| `ZOSCLONES_SCRIPT_OUTPUT_CODEPAGE` | the code page output is written in | UTF-8 |
| `ZOSCLONES_SCRIPT_SYSVAR_<name>` | one system variable, as `SYSVAR` sets | unset |
| `ZOSCLONES_SCRIPT_PASSES` | formatting passes, the original's `FPASSES` | as many as the document needs, to a stated limit |
| `ZOSCLONES_SCRIPT_NORMALIZE` | Unicode normalization | `none`: none is applied unless asked for (section 3 of the specification) |
| `ZOSCLONES_SCRIPT_SEARCH` | how a name with no library is resolved | the libraries in order |

A variable holding a **list** of libraries uses the platform's own list
separator -- `;` on Windows and OS/2, `:` on POSIX -- because that is what a
user's shell and his other tools use, and a project-wide invention would be
one more thing to remember. The operating-system layer answers which it is
(framework.md section 5.1): nothing above that layer asks what system it is
on.

**`ZOSCLONES_SCRIPT_SYSCMD` is deliberately absent from the table above**: see
section 5, which gives it and says why it is not like the others.

## 5. Parameters

| Option | Value | Default | What it does |
|---|---|---|---|
| `profile=` | a source, or `none` | the dialect's standard profile | control words read before the document |
| `libraries=` | a list | the document's own library, and for a file document the directory it sits in | the concatenation searched for imbeds, macros and unqualified names |
| `dialect=` | `dcf4`, `gml`, `bookmaster`, `waterloo` | **none; required** | which language is being processed. Never guessed |
| `device=` | a device description's name | `text` | what the output is formatted for: line length, page depth, fonts, whether it can reorder text |
| `format=` | `text`, `pdf`, `docbook`, `markdown` | `text` | which renderer runs |
| `out=` | a path, a member, or `-` | standard output | where the formatted document goes |
| `messages=` | a path, or `-` | standard error | where messages go. Separate from `out=`, so that output may be a file and messages a terminal |
| `passes=` | 1..N, or `auto` | `auto` | formatting passes. `auto` runs until the references settle or the limit is reached; either way the messages say how many ran, so a count is never a silent guess. A document or shop that needs a fixed number says it, as the original's `FPASSES` does |
| `sysvar.<name>=` | text | unset | one system variable, readable by the document |
| `syscmd` | yes/no | **no** | whether `.SY` may run system commands. Off unless the user turns it on (document-processor.md section 2), and never settable by a document |
| `normalize=` | `none`, `nfc`, `nfd`, `nfkc`, `nfkd` | `none` | normalization of the text, which can change pointed Hebrew and so is never silent |
| `input-codepage=`, `output-codepage=` | a code page the service knows | see section 4 | the pages in and out, chosen independently |
| `continue=` | `yes`, `no` | `no` | whether formatting goes on after an error that is not fatal. What "fatal" means is per message, not per option |
| `index=`, `contents=` | yes/no | from the document | whether to build them, where the document has not said |
| `trace=` | `off`, `macros`, `symbols`, `io`, `all` | `off` | what to report about the run itself, for somebody writing macros |
| `version`, `help` | -- | -- | print and stop. `version` prints what the build is, including the Unicode version the names and normalization come from (section 3) |

**Why `syscmd` is a flag and not a value.** A value invites `syscmd=maybe`.
There are two states, the document may not change either, and the refusal when
it is off names the control word and where it was (`.SY at GUIDE line 41:
system commands are off; script was run without syscmd`).

## 6. Data structures

What a run holds, and where each lives. None of this is the command's: the
command fills `Settings` and reads `Outcome`.

| Structure | What it holds | Lives in |
|---|---|---|
| `Settings` | one field per option of section 5, each with the place it came from (section 3) | `Formatter.Settings`, read-only once the run starts |
| `Outcome` | the highest message severity, the counts by severity, the passes run, and whether output was written | `Formatter` |
| **Symbol table** | the document's symbols (`.SE`, `.SU`): name, value, kind, and whether it is read-only | `Symbols`, one per run |
| **Macro store** | macro definitions (`.DM`): name, the lines, where it was defined | `Macros`, one per run |
| **Input stack** | the nest of open sources -- the document, its profile, its imbeds (`.IM`, `.AP`) -- each with its source, its line and the tag open at that line | `Input`, a stack because an imbed returns |
| **Tag record** | which tags are open, carried per unit (document-processor.md section 4) | the document model |
| **Pass state** | what one pass learned that the next needs: references, page numbers, the contents and index entries | `Passes` |
| **Device description** | line length, page depth, fonts, whether the device can reorder text (`.DR`, `REVERSE`) | a `Device` object, section 7 |
| **Message log** | every message: severity, text, and the identifying details -- source, line, column, the tag open, and the macro the user wrote rather than only the control word that failed | `Messages` |
| **Workspace** | what is being formatted: pending output, the page being built, the keeps and floats not yet placed | DCF's own workspace, whose overlap with the editors' is framework.md section 4.2's open comparison and is not settled here |

Two of these are already written and are not to be written again: a source is
`Sources` and a library concatenation is `Concatenations`. The input stack
holds sources; it does not open files itself.

## 7. Classes

Abstract where more than one thing answers the same question, concrete where
only one ever will. The project's rule is an abstract class with a concrete
subclass per kind (framework.md section 4.1).

| Abstract class | What a subclass is for | The subclasses |
|---|---|---|
| `Renderer` | turning the formatted document into octets | `Renderer.Text`, `.PDF`, `.DocBook`, `.Markdown` (section 5 of the specification) |
| `Device` | what the output medium can do and how wide it is | `Device.Line_Printer`, `.Terminal`, `.Page` (PDF), `.None` for formats that paginate themselves |
| `Message_Sink` | where a message goes | `.Console`, `.File`, `.Both`, `.Collecting` for the test suite |
| `Dialect` | the control words and tags a dialect has, and how it differs | `.DCF4`, `.GML`, `.BookMaster`, `.Waterloo` (deferred) |
| `Source` | where lines come from | exists: `Sources.Member`, `Sources.Stream` and its sequenced kinds |
| `Library` | where members come from | exists: `Libraries.PDS`, `Libraries.Filed` and its formats |

`Symbols`, `Macros`, `Input`, `Passes` and `Messages` are **packages with
state, not classes**: there is exactly one of each per run, nothing varies by
kind, and a class would be an abstraction over one case -- which is the
mess rule 0a exists to prevent as much as any other.

`Dialect` is a class rather than an enumeration because the dialects differ in
behaviour and not only in which control words exist: that is what "compatibility
is explicit, never approximate" (document-processor.md section 2) comes to in
code. The `dialect=` option names the subclass; nothing else in the formatter
asks which dialect it is.

## 8. Messages and exit status

| Exit | Meaning |
|---|---|
| 0 | formatted; no message above a warning |
| 1 | formatted, with errors; output was written and says so in the messages |
| 2 | not formatted: the document, a library or an option was wrong |
| 3 | not formatted: something the program itself could not do |

A message carries what section 6's log holds. An exit status is never the only
report: the messages say what happened, and `--trace` says what the run did.

## 9. Open questions

None of these is a question for Shmuel: each is answered by a manual that is
not yet ingested, or by the writing itself.

1. Which option names the `(` form takes, and which abbreviations of them,
   once SH35-0070-07 is in hand. Section 2 accepts the form; the table of
   names is the manual's.
2. What the original's own default is for `FPASSES`, which decides whether
   `auto` or a fixed count should be the default this command ships with.
   Section 5 takes `auto` and reports the number run, which is right either
   way; only the default changes.
3. Whether a device description is a file the user may write or a built-in
   table of the few devices that matter. The first is more useful and is a
   format to specify, so it needs its own section before it is written.
4. Whether `trace=` output is a message sink or a stream of its own.
5. How the tag record of document-processor.md section 4 is carried, which
   that specification already lists as ours to settle; the command's side of
   it is only that `trace=macros` has to be able to print it.
