# Framework for PC implementation of mainframe software

Draft by Claude (Opus 5.5), 13 December 2026. Sections 1 to 4 follow Shmuel
Metz's outline. They are the shared constraints for all three projects. Items
marked **Decide** are still open.

## 1. Choice of languages

### 1.1 Implementation

| Part | Recommendation | Why |
|---|---|---|
| Performance critical: editor buffer, find and change, formatter, code page conversion | Ada (GNAT), with a C interface | Working assumption (Shmuel, 14 December 2026). Its checks catch column and length errors early; ooRexx's native interface is C and C++, and Ada can call C and be called from C |
| Small load: utilities, dialogs, configuration, builds, tests | ooRexx | Shmuel's preferred scripting language, and users can change it |
| Panels, messages, skeletons, tables | Data files | Not program code |

**Alternatives for the performance-critical part** (checked 13 December 2026):

| Language | Assessment |
|---|---|
| Ada (GNAT) | **Assumed.** Viable on all four platforms. Free, part of GCC, and its run-time license lets us choose our own. Ranges, strict types and tasking suit records and columns. It can call C and be called from C, so Rexx is reachable, but through declarations we write. Fewer contributors know it |
| PL/I (Iron Spring 1.4.1) | Not viable as the main language. Linux and OS/2 only, and 32-bit, so it can't load the 64-bit ooRexx in the same program. Closed source, so we couldn't port it. Programs built with it may be distributed under any terms |
| PL/I (Rocket Open PL/I) | Commercial. Documented for Windows and Linux; no macOS or BSD found |
| C++ | The alternative if Ada proves unsuitable |
| Rust | Safer with memory than C++; calls to Rexx go through a C interface |

**Calling ooRexx without C++** (tested 14 December 2026). ooRexx's native interface
(`oorexxapi.h`) is a set of structures holding tables of function pointers; the C++
member functions in it are only conveniences. A routine written in plain C, built with
GCC 16.2 as a DLL, ran under ooRexx 5.2. One trap: in C the header declares the
context types as pointers, so `RexxCallContext *` comes out as a pointer to a pointer,
while the interpreter passes a pointer to the structure; the C code has to cast. Ada
won't use the header at all: it declares the same records and function tables with
`Interfaces.C`, or calls a thin C layer. Source: [c-api-test](c-api-test/).

**Quality of GNAT's code.** GNAT uses the same GCC optimizer and code generator as
C++. A small test on 100,000 80-octet records (GCC 16.2, x86-64, on a shared public
server, best of three runs, seconds for 60 passes):

| Test | C++ -O3 | Ada -O3, checks on | Ada -O3, checks off |
|---|---|---|---|
| Find a string in columns 1-72 | 0.33 | 0.32 | 0.31 |
| Translate through a 256-octet table | 0.18 | 0.17 | 0.18 |

The server is noisy: some runs took two to four times as long. It shows no
penalty for Ada in simple loops, and says nothing about strings, memory
allocation or the rest of the run-time library. Source: [ada-test](ada-test/).

**Rule (decided):** never turn off array and string bounds checking, in test or
release builds.

- *Ada:* no `-gnatp`, and no `pragma Suppress` of index, length or range
  checks. The build fails if either appears. Data passed to or from C
  has no bounds, so check its length where it enters and leaves.
- *C++:* plain arrays and pointers are never checked, so they are not used for
  data. Use checked containers and build with the library's hardening on.

**Preference (Shmuel):** PL/I, if there is ever an open 64-bit compiler for
AMD/Intel that supports the full language. None is known now.

**Assume Ada** (Shmuel, 14 December 2026). Its checks catch column and length
errors early, which matters more when much of the code is AI-written. The language
has evolved since 1983, and the code exploits the features added since then that
have become stable (Shmuel, 25 December 2026):

- *Use:* modular types, child packages and Interfaces.C (Ada 95); the standard
  containers (2005); preconditions, postconditions and subtype predicates (2012);
  controlled types for resource ownership, so a file handle or a library lock is
  released on an exception.
- *Polymorphism and overloading are wanted.* Dispatch where the variation is
  open-ended -- a member backed by a legacy library or by a Unix file, a code page
  converter per encoding, a display device -- using Ada 2005 interfaces. Overload,
  operators included, where it makes the code read as the problem does: a length is
  not an index, and a sequence number is neither. Distinct types for a code point
  count, a cluster column and an octet offset let one name per operation serve all
  three, and the compiler then refuses the confusions section 3 is about.
- *Two facts, not prohibitions:* a tagged type does not cross to C, so anything
  passed to or from ooRexx is a plain record whatever the Ada side holds; and
  dispatching is an indirect call, so in an inner loop that profiling shows to
  matter, a static call may be needed. Measure before assuming either.
- *Avoid unless there is a stated reason:* clever generics, which make review and
  diagnosis harder; and Ada 2022 features, until GNAT support is even across the
  four platforms.

### 1.2 Macros

**Decided:** the Rexx macro interface applies only to ISPF; see
[ispf.md](ispf/ispf.md), section 8. DCF has its own macros, and Wylbur its own command
language.

## 2. Codepage issues

- Keep the code page with each file or library, not as one global setting.
- Never guess silently. If the code page is unknown, say so and ask.
- EBCDIC 037 and 1047 differ in the brackets and a few other characters. The
  wrong choice damages source code without any error message.
- Hebrew: EBCDIC 424 and 803; PC 862, ISO 8859-8 and Windows 1255.
- PC: code pages 437 and 850, and at least ISO 8859-1 (Latin-1) and ISO
  8859-15 (Latin-9) (Shmuel, 27 December 2026). These are baseline, not
  special cases: the conversion service supports them for every project,
  and the test corpus carries a file in each.  Latin-9 differs from
  Latin-1 in eight positions, the euro sign among them, so a file in one
  read as the other is damaged without an error, as 037 and 1047 are.
- Double-octet text: shift-out and shift-in take up columns.
- Line ends: LF, CR LF and EBCDIC NEL, and record files with no line-end
  character at all.
- An unchanged file must be written back octet for octet, including octets the
  code page doesn't define.

## 3. Unicode issues

**The whole range, not the BMP** (Shmuel, 25 December 2026). UCS-2 is ruled out.
Its one advantage is fixed-width indexing, and section 3 gives that up anyway by
counting grapheme clusters for columns and code points for commands; widening it
to UTF-16 to reach the astral planes buys variable width and surrogate pairs
together. Section 2's rule that an unchanged file is written back octet for octet
cannot be kept in a form that cannot represent U+10000 and above. DCF needs plane
1 for Mathematical Alphanumeric Symbols, and names need plane 2 for the later CJK
extensions. Hebrew is the one argument the other way -- the letters, the points
and the cantillation marks are all in the BMP -- and it is not enough. In Ada the
choice costs nothing: `Wide_Wide_Character` and `Wide_Wide_String`,
`Ada.Wide_Wide_Characters.Handling` and `Ada.Wide_Wide_Text_IO` have been
standard since Ada 2005 and 2012, so `Wide_Character`, which is the 16-bit BMP
type, is simply the wrong one to use.

- **Columns, characters and octets.** RECFM=FB, column bounds, sequence fields
  and block operations assume these are the same. In UTF-8 they are not, so the
  documentation of each command must say which it uses: commands count code
  points, column numbers count grapheme clusters, and octets are the storage
  layer's business, never a command's unit.
- **Record length.** Where a record length applies, it is a hard limit in code
  points: report an over-length line, never truncate silently. A Unix file
  carries no record length. ISPF grafts one on per edit session -- the Edit Entry
  panel's Record Length field loads a z/OS UNIX file's variable-length records as
  fixed-length and saves the file that way, and refuses to start the session if
  any record is longer (z/OS ISPF Edit and Edit Macros, SC19-3621-70).
- **Combining marks.** Hebrew points and cantillation marks take no column.
- **Bidirectional text.** Store it in logical order and reorder it only for
  display. Block copy over mixed text needs a defined meaning.
- **Normalization.** Never applied without being asked for. Even NFC rewrites
  Hebrew presentation forms and can reorder points.
- **Comparison.** SORT, FIND and case conversion need a stated rule: binary,
  EBCDIC order or Unicode collation.


### 3.1 What Ada gives us, and what it does not

Checked 25 December 2026 against the GNAT manuals and the libraries' own pages.

In the language and the standard library:

- `Wide_Wide_Character` and `Wide_Wide_String` (Ada 2005) for the full code-point
  range; identifiers may hold Unicode letters, and the RM defines program text in
  ISO/IEC 10646 characters rather than in octets.
- `Ada.Strings.UTF_Encoding` and its children `.Strings`, `.Wide_Strings` and
  `.Wide_Wide_Strings` (Ada 2012): conversion among UTF-8, UTF-16 and the three
  string types, with BOM handling. Note that `UTF_8_String` is a subtype of
  `String`: the encoding is a convention the compiler does not check, which is one
  more reason for the distinct types section 1.1 asks for.
- `Ada.Wide_Wide_Characters.Handling` (Ada 2012) for Unicode-aware classification
  and simple case mapping, and `Ada.Wide_Wide_Text_IO` for I/O in code points.
- GNAT reads source as Latin-1 by default and accepts only Latin-1 in identifiers;
  UTF-8 source needs `-gnatW8`, UTF-8 files through Text_IO need the form
  parameter `WCEM=8`, and the tools take `--wide-character-encoding=8`. GNAT also
  ships `GNAT.UTF_32`.

Not in the standard, and therefore ours to write or to borrow: normalization,
the Unicode Collation Algorithm, full case folding, grapheme-cluster and word
segmentation, and code-page conversion. Section 7.1 and section 7.2 are about the
first and the fourth of these; section 2 is about the last.

The libraries, as of 25 December 2026:

| Library | State |
|---|---|
| VSS (AdaCore) | **Archived 6 Oct 2025, read-only.** "This repository is deprecated. VSS has been split into smaller more focused projects." Do not start from it |
| vss-text (AdaCore) | The successor for text: "A high level Unicode text processing library", Alire crate `vss_text` 27.0.0, Apache-2.0 with LLVM exceptions. Marked work in progress. Has dropped multiple internal encodings "in favor of a single internal encoding (likely UTF-8)". Its pages claim no normalization, collation, case folding or segmentation -- grapheme clusters appear only as a goal for iteration. Needs **GNAT >= 16** and uses Ada 2022 features, which section 1.1 avoids until GNAT support is even across the four platforms |
| vss-extra (AdaCore) | JSON, Regexp and XML on top of vss-text; Alire crate `vss_extra` 27.0.0. To be split further and "might ultimately disappear" |
| UXStrings (Pascal Pignard) | Independent. Stores text as `Wide_Wide_Character` internally; converts ASCII_7, Latin-1, UTF-8, UTF-16BE and UTF-16LE |
| Matreshka | The fullest Unicode database and collation of the three, and the least maintained |

Neither successor's pages show a tag, a release or a last-commit date, so how
active they are is not established. **Not decided:** whether to depend on
vss-text at all. Its GNAT 16 floor conflicts with section 1.1, and what we most
need from a library -- normalization and collation -- is what it does not claim
to provide.

### 3.1 The Unicode algorithms: ICU4C (decided 29 December 2026)

The survey above asked which **Ada** library to use. It was the wrong
question, and a first draft of this section overstated why: it said that none
of them implements the algorithms the work needs, which is not true of
Matreshka. Matreshka's own description claims case conversion and folding,
normalization and collation -- real coverage of part of this -- and the
objection to it in the table above is maintenance, not scope. What no Ada
library here is shown to do is the rest: the bidirectional algorithm (UAX #9),
line breaking (UAX #14), grapheme clusters (UAX #29), East Asian width, and
lookup of a character by its Unicode name. A search on 29 December 2026 found
nothing on Matreshka's bidi, line breaking or character names, which is not
the same as establishing that it has none; what it establishes is that a
dependency cannot be taken on the strength of it. Those algorithms are in C
libraries, which Ada binds as a matter of course.

The candidates, checked 29 December 2026:

| Library | What it does | Licence | State |
|---|---|---|---|
| [ICU4C](https://icu.unicode.org/) | UAX #9, UAX #14 and UAX #29 (break iteration), normalization, case folding, collation, character database, character names, code-page conversion | [Unicode License V3](https://chromium.googlesource.com/chromium/deps/icu/+/refs/heads/main/LICENSE), permissive | ICU 79.1, 22 October 2026 |
| [FriBidi](https://github.com/fribidi/fribidi/) | UAX #9 only | LGPL-2.1-or-later | 1.0.14 |
| [libunibreak](https://github.com/GerHobbelt/libunibreak) | UAX #14 line breaking, UAX #29 word and grapheme breaking | zlib | 7.0 |
| [utf8proc](https://github.com/JuliaLang/utf8proc) | normalization, case folding, grapheme boundaries, character width, categories | MIT, with the Unicode data licence | 2.11.x |

**The decision is ICU4C**, for three reasons, of which the first is the one
that settles it.

**Nothing else supplies character names.** document-processor.md section 3.1
requires a character to be writable by its Unicode name, matched by the loose
matching of UAX #44, with Name_Alias and the algorithmic names included. ICU
has that lookup; FriBidi, libunibreak and utf8proc have none of it among them,
so choosing them means carrying and parsing the Unicode character database
ourselves -- which is to say writing the part of ICU we would have been
avoiding.

**One Unicode version instead of three.** script-command.md requires the
program to report the Unicode version it uses. Three libraries mean three
versions, each moving on its own schedule, and a document could then be
hyphenated by one version's rules and reordered by another's. libunibreak's
own notes have carried exactly that kind of gap -- Unicode 15.0 for line
breaking beside 15.1 for word and grapheme breaking, with no plan stated for
closing it (the fork's README, February 2024; not confirmed against 7.0).

**Licence.** ICU is under the Unicode License, which a MIT program may use
without conditions on the program. FriBidi is LGPL, which puts relinking
obligations on whoever ships a binary. That is not a reason to call FriBidi
unusable, and it is a reason not to take it when a permissive library does
more.

**What it costs, and what to do about it.** ICU is large, and the bulk of it is
data for locales and converters that this work does not need; its own footprint
guide says a minimal configuration still covers bidi, normalization and break
iteration, so the build takes a data filter rather than the full set. ICU4C
also decorates its C symbols with the release number (`u_charFromName_79`), so
the binding either builds with renaming off or binds the versioned names
deliberately; either way the choice is written down where the binding is, not
left to a header macro. And this is a C dependency on all four platforms, which
BUILD.md must state for each.

**What this does not decide:** collation, which no part of the work needs yet,
and whether anything else in the program uses ICU for text handling. The
structures of dcf/design.md section 2 are unchanged by this: they were written
to be independent of which library implements the algorithms, which is why the
dependency could be settled after them.

## 4. Candidates

These are unrelated projects. Each has its own design, code, syntax,
documentation and schedule, and none waits for another.

| Candidate | File |
|---|---|
| DCF and extensions | [document-processor.md](dcf/document-processor.md) |
| ISPF | [ispf.md](ispf/ispf.md) |
| Wylbur | [wylbur.md](wylbur/wylbur.md) |

### 4.1 Shared packages

The projects stay independent -- none waits for another -- but independence
does not forbid a shared library (Shmuel, 27 December 2026: "There is utility
in share packages for, e.g., workspace, PDS simulation"). Each candidate below
is a candidate, not a decision.

#### The names, and what each one is

Shmuel set the taxonomy on 27 December 2026, and it governs the packages,
the types and the operations:

```
source
    concatenation member
    unsequenced stream
    sequenced stream
    wylbur stream
concatenation
library
    iebcopy
    pds
    gz
    tar
    zip
```

Read downward, these are four distinct ideas, and the code keeps them
distinct ("don't conflate container with concatenation" -- Shmuel, same
day):

* a **library** holds named members with none picked out. It is searched.
  The abstract class is `Libraries.Library`, and each format is a subclass
  that knows only its own storage: `Libraries.PDS` (a directory, the
  working form, one member to a file), `Libraries.Tar`, and in turn zip,
  gz and IEBCOPY unload. Adding a format adds a package and changes
  nothing else.
* a **concatenation** is an ordered list of libraries, searched in turn.
  It is not a library: a program that wants one library asks that
  library. The first part holding a name wins, as on z/OS; a member's
  attributes come from the part it was found in; a part may itself be a
  concatenation.
* a **stream** is a sequential octet stream -- the sequential data set,
  the file on its own. It has no members, so it is not a library and
  never a part of a concatenation.
* a **source** is what a program actually reads, and it comes in four
  kinds. Nothing else is a source. Reading one library means a
  concatenation of one part, which is what a DD naming one data set is
  -- distinct types, so nothing is conflated.

**Writing through a concatenation goes to the first part.** That is what the
original does: a DD whose concatenated data sets are opened for output writes
to the first of them, and an ISPF edit of a member found further down the list
saves to the first library. It is not a caller's invention, so it belongs
here. A library is written through the library class (`libraries.ads`,
"Writing"), so a chain directs a write at a part without knowing the part's
format, exactly as it directs a read at the part that answers.

Three things follow, and the chain says all three:

  * a write goes to the first part, whatever part a READ of that name would
    find -- which is the surprise the `write-to` line exists to prevent;
  * it is refused, with the format named, where the first part cannot take a
    write. That is a property of the format and differs between formats: a
    zip can add and replace members at the expense of space (Shmuel, 28
    December 2026), and `Libraries.Filed` answers False only as the default
    for a format whose writing is not written yet;
  * a member written into the first part HIDES any of that name further down,
    and `Shadows_On_Write` says so before the write, so a caller can tell the
    user what it is about to make unreachable. A delete, likewise, takes the
    name out of the first part only, and is refused -- naming the part that
    does hold one -- rather than reaching into part 3.

A caller that means some other part writes to that part itself, through
`Library_Of_Part`, the library a part denotes, descending through a part that
is itself a chain. (I first argued that writing did not belong here at all,
reasoning from the fact that the library class had no write operation. That
is the inversion section 8, rule 0f now forbids: the class was unfinished, not
closed.)

**A name in more than one part is shadowed, and a caller can see it.** The
first part holding a name wins, so the copies behind it are not reachable
through the chain at all; a listing that showed only the winner would hide
that. A chain therefore walks on (`Next_Part_Holding`), and a program that
writes into the first part a name a later part holds says what it has just
hidden. That is the least astonishing behaviour (section 8, rule 0d), not an
extra: on z/OS it is the commonest surprise a concatenation produces.

**A cycle is refused however deep it is.** A part that is a chain may not be
one from which this chain can be reached: not only "a concatenation cannot
contain itself", but A containing B containing A, which would search for
ever. Reachability is checked when the part is added, where it can still be
refused, and not when a name is looked up.

**A member's statistics contract comes from the part it was found in**, as its
attributes and its code page do: `Statistics_Held` and `Statistics_Mapping` of
a chain take a member name, because the answer is the holding library's and a
chain of a PDS and a tar has no single answer.

What the four kinds of source differ in is **numbering**, so numbering
belongs to the class: every source answers how many lines it has and what
each line's text is, and says whether it carries numbers of its own.

| Kind | Where its lines come from | Numbers |
|---|---|---|
| concatenation member | the library the chain resolves to | none of its own |
| unsequenced stream | the file, divided on line ends | none at all |
| sequenced stream | the same, with the sequence field taken **out** of the text | a whole number from a fixed column range, 73 to 80 by default |
| wylbur stream | WYLBUR edit format blocks, decompressed | fractional, stored beside the text and never in it |

Line numbers are kept in **thousandths** throughout, because WYLBUR's are
fractional and a sequence number in columns is whole: 12 345 stands for
12.345, and 12 000 for sequence number 12. One type for both means a
renumber, a range and a comparison are written once. A numbered source may
still hold a line with no number -- a record too short for the field --
and that is reported as no number, not as zero.

**A line number is a union of three states**, and the type holds the
distinction rather than a convention around it: *absent* (the line has no
number of its own, and there is no value to read, so none can be read as
zero), *whole* (ISPF's and IEBUPDTE's, digits in columns of the record), and
*fractional* (WYLBUR's, kept beside the text). The two numbered states carry
thousandths, so one comparison still serves both and a whole 100 equals a
fractional 100.000 -- the same line written two ways. A number is made by
naming its scheme, and shows itself accordingly; nothing else is consulted.

The reason is the record: while the number was one scalar with the scheme
kept somewhere else, both wrong renderings were written -- no number shown as
`0.000`, and an ISPF number shown as `100.000` -- and each was caught by a
comment or a caller's guard instead of by the type. A comparison that mixed
them was possible too: a line with no number ordered against one that has, by
reading the absence as zero. Those three are now refused or unsayable.

A line's **modification level** is a union of the same shape, and for the same
reason: 00 is a level, so the absence of one cannot be a value inside the
range. It is *recorded* (a level of 0 to 99) or not recorded, and nothing
inside the type stands for "none".

**How a number is SHOWN belongs to the numbering, not to the type** (Shmuel,
30 December 2026: "x,y is Wylbur; IPF uses integers"). `x.y` is WYLBUR's
form, because WYLBUR's numbers are fractional and 12.345 is an ordinary one
there. ISPF's are integers -- digits in columns of the record, where a
fraction cannot be written -- and so are IEBUPDTE's, so showing one as
`100.000` puts a fraction on a number that cannot have one. One type holds
both, which means the number itself cannot say which form it wants: the
SOURCE is asked, each kind answering for its own numbering, and a line with
no number shows as dots the width of the form in use. Nothing rounds a
number away to fit a form: a number that does carry thousandths is shown with
them whatever the scheme, because hiding part of a datum is worse than
showing a form the scheme does not use.

**In DCF, `x.y` is for WYLBUR input alone.** Everything else it reads is
numbered in integers, or not numbered at all, and a message that cites an
input line cites it in the form that input uses -- a physical line number or
an ISPF sequence number as an integer, `x.y` only where the input is WYLBUR's.
DCF reads no numbered input yet; the rule is recorded here so that whoever
adds it does not have to discover it from a report that claims a fraction.

The four kinds stand side by side, not crossed: a member stored in WYLBUR
edit format, or with a sequence field, is not a fifth kind but that stream
kind read over the member's octets. The numbering is the stream kind's, the
member is where the octets came from, and the library's attributes come with
them, so a member's code page is not lost by reading it that way. WYLBUR's
own members are stored exactly so, which is why this is the ordinary case
and not a corner of it.

#### ISPF and WYLBUR numbering

**Requirement** (Shmuel, from the original simulated-PDS requirements,
restated 28 December 2026): the simulated PDS supports ISPF numbering and
WYLBUR numbering.

ISPF keeps the numbering with the data set, not in the records, so the
member's entry carries it beside the statistics -- a fourteenth field,
`numbering`, one of `none`, `std`, `cob`, `stdcob`, `wylbur`. An entry file
written before that field existed still loads: an absent field reads as
`none`.

| Numbering | Where the number is | How wide the number is |
|---|---|---|
| `std` (NUM ON STD) | the **last** eight columns of a fixed-length record, the **first** eight of a variable-length one | **six digits and a two-digit modification level** where the member has statistics; eight digits where it has none |
| `cob` (NUM ON COB) | columns 1 to 6, fixed-length records only | six digits, whatever the statistics say |
| `stdcob` (NUM ON STD COB) | both fields; the standard one is the number by default, the COBOL one on asking | each field as above |
| `wylbur` | not in the record at all: beside the text, in thousandths | see below: not yet settled |

The standard field is eight columns wide, and what sits in them depends on
whether the member carries statistics (Shmuel, 30 December 2026: "ISPF 6 +
change level"; *z/OS ISPF Edit and Edit Macros*, SC19-3621-70, "Sequence
number format and modification level"). With statistics, "standard sequence
numbers are 6 digits followed by a 2-digit modification level number", and
that level "reflects the modification level of the member when the line was
created or last changed": `00040002` is line **000400**, last changed at
level **02**. With STATS off, or in a sequential data set, they are "8
digits, right-justified within the field". A reader that takes all eight
columns as the number reads that line as 40 002, which is not a smaller
number but a different line, so the statistics are part of the answer in the
same way the record format is.

The level is a datum of the LINE, not of the member: the member's own
modification level is in its statistics, and these two are not the same
number. It is read and kept, because a renumbering that wrote eight digits
over it would destroy what ISPF recorded, and nothing here invents or
discards a datum somebody else stored.

IEBUPDTE's sequence field is eight characters too, and they may be
**alphanumeric**: `SEQFLD` takes "the starting column (up to column 80) and
length (8 or less)", the default being "738 ... that is, an 8-byte sequence
number beginning in column 73", and `SEQ1`, `SEQ2` and `NEW1` "specify eight
(maximum) alphanumeric characters" (*z/OS DFSMSdfp Utilities*, SC23-6864-70,
IEBUPDTE). An alphanumeric sequence field is not a line number in the sense
used here, and nothing in this project reads one yet; it is recorded so that
whoever adds IEBUPDTE support does not have to discover it from a failure.

WYLBUR's own range is **not settled** and is not asserted anywhere in this
code: a comment in `sources.ads` claimed 99999.999 on the strength of
`@SERVICE`'s fullword form, with no document behind it, and the question of
whether WYLBUR's numbers are six integer digits and three fractional or five
and three is open (Shmuel, 30 December 2026: "Wylbur 6.3 5.3?)"). Until a
source settles it the type holds the larger of the two, which costs nothing,
and no part of this project refuses a number for being too large for WYLBUR.

The same `NUM ON STD` means different columns on a FB and a VB data set,
which is why the record format is part of the answer and not a detail of
it. A member said to carry `std` numbering whose record format was never
recorded is **refused**, with a message saying what is missing: putting the
number over the data would be worse than declining. It can still be shown,
because a user asking what is wrong must not be refused the one thing that
would tell them.

A reader does not work out which kind to open: it asks for the member and
gets the source the numbering implies -- a sequenced stream over the
member's octets for the ISPF kinds, the WYLBUR kind for WYLBUR's. In every
case the number comes **out** of the text, so renumbering cannot change
what a line says.

#### Member operations, and the space they use

**Requirement** (Shmuel, 25 December 2026, with his ruling of the 28th): the
library handles members added, deleted and replaced, and the space reuse that
follows. Line operations are the editors' workspace's (4.2).

**The structure** (Shmuel, 28 December 2026: "compress is a sign that you
designed the wrong data structure"). It is, and this one does not need one.
A freed cluster goes back to the library's free list and is handed to the next
member that needs it, so nothing is ever compacted and no user is told to run
a utility to recover space that was never anybody else's. That is the default
and the only structure here.

The original's behavior is kept as an emulation, asked for by name
(`reuse=compress`), for a test or a user measuring a real data set against
this one: there a deletion wastes the space until a compress reclaims it, as
it does on the real thing. Nothing in the implementation depends on that mode,
and nothing new should be written that needs it.

**The simulation** (Claude, 28 December 2026). The space is simulated, not
only the directory: the volume's units, an allocation and a directory size, so
that "out of space" and "directory full" can happen here as they do there --
ISPF and Wylbur users meet both, and code that can never meet them is code
that was never tested.

**The unit is the cluster** (Shmuel, 28 December 2026: "Count in clusters").
It had been "block", which conflated two things -- a block is a record-
blocking unit, BLKSIZE, how many records go into one physical write, and on a
PC it has no relevance at all -- and then the sector, which is the device's
unit of transfer and not the file system's unit of allocation. A file
occupies whole clusters, the cluster is what the file system hands out, and
it is the one unit every volume has: a tmpfs, a procfs or an overlay has no
device to ask for a sector and allocates all the same. So the space words
here are clusters.

**The unit belongs to the library, not to the medium** (Shmuel, 28 December
2026: "The allocation unit is the cluster size when the library was created;
it does not change if you copy it to another device"). It is the cluster of
the volume the library was created on, recorded in the entry file's header,
and it travels with the library: copy it to a stick that allocates in 32 KiB
and its members still cost what they cost where it was made, so its reported
space does not change under it. The volume underfoot is read all the same
and named where it allocates otherwise, since a user wondering about a
number should see both. The device's sector is read and reported beside them, as
information, and is "none" where there is no device. A real allocation is in
tracks and cylinders above both, and a caller that cares converts: this
simulation will not pretend to a geometry no file system has. The directory
is still counted in directory blocks, because a partitioned data set's
directory really is allocated in 256-octet blocks.

| What | Where it comes from |
|---|---|
| Cluster size (the allocation unit) | recorded, in the entry file's header, from the volume the library was created on |
| Device sector | read, from the device, and none where there is no device |
| Allocation (in clusters), directory blocks, reuse policy | recorded, in the entry file's header |
| Used clusters | derived, from the sizes of the members' files, generations included |
| Wasted clusters | 0 under the structure; recorded, while the original is being emulated, because a member that is gone leaves nothing to count |
| Free clusters | allocation less used less wasted |

A concatenation reports space part by part, in octets, and never a total: its
parts allocate separately, each in a unit of its own, and some parts -- a
tar, a zip, an unload -- allocate nothing of their own at all.

**Call through the official header, macro or copy book** (Shmuel, 28
December 2026: "use official copy, header and macro files rather than magic
numbers"). Where a system or vendor publishes a declaration -- a C header,
an assembler mapping macro, a copy book, a published table -- the code calls
through it and lets the compiler work out the numbers. Transcribing a
structure's layout or a composed control code into this tree makes a copy
that nothing keeps in step, and naming the number does not change that: a
named constant labels the dependency, it does not remove it. In Ada that
means a small C file beside the body, including the system's header and
returning the one value, rather than a transliterated record. Where nothing
official declares the number -- a format's own constants, such as a tar
block or a partitioned data set's directory entry -- the code names the
document it comes from, and BIBLIOGRAPHY.md cites it. Vendor source stays
out of the tree either way (section 8).

**Every visible major data structure states its architectural level**
(Shmuel, 28 December 2026: "in all visible major data structures, include an
architectural level", and "part of the structure itself, so it's not limited
to specific file systems"). The level is part of the structure, not a comment
on it, and a reader that meets a level it does not know says so rather than
reading the rest by guesswork. So far: the entry file's header word (level
2), the first line of a code page table ("zosclones-codepage-table 1"), and
the code page extended attribute, which holds the level, a blank, then the
page, the same on an NTFS alternate data stream and a POSIX user attribute.
A new persistent structure carries one from its first version.

#### Record I/O

**Requirement**: framework.md lists record I/O -- RECFM, LRECL, line ends --
as a service for all three projects, and section 2 requires that conversion
go through the code page service.

**Records are not lines.** A source presents lines, split on the line ends a
text file uses; this service presents records, as a record format and a
record length define them. On z/OS the two are the same thing seen from two
sides, and they part company the moment a record holds an octet that happens
to be a line end: a record of eighty octets is eighty octets whatever is in
them. Splitting on content would corrupt a binary member, and padding is a
record question that a line has no answer to.

| Format | What a record is |
|---|---|
| F, FB | exactly the record length; the member's octets must divide into whole records, and octets over are an error that says how many |
| V, VB | a four-octet descriptor word, length first, then the record; the descriptor describes the record and is not part of it |
| U | no record structure: the member is one record |

**BLKSIZE has no relevance here** (Shmuel, 28 December 2026: "BLKSIZE has no
relevance on PC, and the natural unit for DASD I/O on a PC is a sector"). A
block size says how many records a channel program writes in one revolution
of a device this software does not have; a PC reads and writes sectors, and
the file system chooses them. So F and FB give the same records, V and VB
give the same records, and nothing here takes a BLKSIZE as input. The space
accounting is in clusters, the file system's allocation unit, for the same
reason (4.1, "The unit is the cluster").

A member carried in from a real data set may have had one, and where a user
needs it kept for writing back it is an attribute to record beside the
others -- a datum about where the member came from, never a number this
service acts on. A spanned record is refused by name rather than read as an
unspanned one, which would truncate it silently.

**What it will not do**, which is the half that matters:

- it guesses no format and no length -- both are recorded, and a read with
  neither says what is missing;
- it converts nothing by itself: octets are octets until a caller hands over
  a page from the code page service, and conversion goes through that page;
- it substitutes nothing. An octet a page leaves undefined is reported with
  its position and its value, and a character a page cannot hold is refused
  on the way out, rather than transliterated, dropped or turned into a
  question mark;
- it pads with a space taken from the page, not with a constant, so a fixed
  record pads with X'40' in EBCDIC and X'20' in Latin-1 because that is where
  the space is -- those numbers appear nowhere in the code;
- it truncates nothing: a record longer than the record length is an error
  naming the record and both lengths.

`pdsutil --records <library> <member>` is the first caller: it reads a member
as the records its entry describes, in the code page its entry records, and
tells a member with no record format recorded what is missing.

#### Generations

**Requirement** (Shmuel, 28 December 2026): "part of a library definition is
how many generations to keep". The number is the library's, not a member's and
not a caller's: a library told to keep three keeps three of every member, and
a library whose definition says nothing keeps the current copy alone -- not
some number nobody chose.

Replacing a member puts the copy that was current into generation 1 and rolls
off whatever falls past the number kept. Nothing below it moves: a generation
keeps the name it was made with.
Deleting a member deletes its generations with it: they are the member's
history, not the library's. Recovery makes a generation current again, and
what was current becomes generation 1, as ISPF's recovery does. The generation
BECOMES the current copy; it is not copied into it, so a library that keeps
three generations holds three distinct copies and never two with a twin.

A generation lives in a file beside the member, named for it -- ALPHA.G0007 --
and that suffix is not a member name (member_names.ads admits no dot), which
is what makes it safe: no member can collide with a generation file. Opening
a library passes over those files rather than refusing them.

**The number says WHEN a generation was made, not WHERE IT SITS** (Shmuel,
28 December 2026: "refactor so library copy is not necessary"). It rises with
each generation made and is never reused, so the newest is the highest and the
counting -- generation 1, generation 2 -- is read off the order of the numbers
rather than written into the names. What follows is the point of it:

  * making a generation is **one rename** of the current copy, and copies no
    content at all;
  * a recovery is **two renames**, the second undoing the first if it fails;
  * nothing is ever shifted, so no command has a chain of renames that could
    be left half walked, and none needs the library copied to be safe.

Until 28 December 2026 the number was the position, ALPHA.G01 being the
newest, so a push renamed every generation down a place and copied the current
member into G01. An entry file of level 2 or less names them that way: it is
read as it stands -- under that naming the lowest number is the newest -- and
converted at the first write, oldest first, from a number past the positional
ones, so that an interrupted conversion carries on where it stopped.

A generation is a copy, so it occupies the library it is kept in and is
counted in the used clusters. A library that counted only current copies would
promise room that is not there.

#### The directory

A directory block holds 256 octets; an entry costs twelve, and thirty more
where the member carries ISPF statistics -- so a library of members with
statistics holds fewer of them in the same directory, which is the arithmetic
users meet.

**A sector is the volume's, not the library's** (Shmuel, 28 December 2026:
"You did *NOT* change to sectors. Look up sector in a PC context", after a
first attempt renamed every block to a sector and left the model alone). On a
PC a sector is the smallest unit the device reads or writes -- 512 octets, or
4096 on an Advanced Format drive, which may present 512 to the operating
system while writing 4096 underneath -- and it is fixed by the device. The
file system allocates in clusters, each a whole number of sectors, and a file
occupies whole clusters however few octets it holds. None of that is anybody's
to state: a library that stated its own sector size was a block size wearing
the word sector, and charged members by arithmetic no device performs.

So the geometry is read from the volume the library sits on
(`pds/src/volume_geometry.ads`, one body per operating system: the file
system's cluster from GetDiskFreeSpaceW or statvfs, and the device's own
sector from the alignment query or sysfs), a member is charged whole
clusters, and the counts are given in clusters, the unit the file system
allocates in. What a library states is its allocation -- how much room it is to
have -- which is a simulated quota and no device's property. Space is
simulated only where the volume answered and the library states an
allocation; otherwise the counts answer 0, meaning "not modelled" rather than
"none".

On the machine this was written on: 512-octet sectors, 4096-octet clusters,
so eight sectors to the cluster and a seven-octet member costing 4096 octets.
Tests compute what they expect from what the volume reports, never from a
number of their own, since a test that states a sector size tests arithmetic
the real thing does not do.

Both checks -- directory and data -- happen before anything is written, so a
refusal leaves the library as it was, and the member's file is written through
a temporary renamed over it. The refusal names what would make room: so many
blocks needed, so many free, so many wasted, and whether a compress would be
enough. "Out of space" alone tells a user nothing they can act on.

Where a sequence number sits is recorded, never inferred, because nothing
in the octets can tell: the same file read unsequenced has the field as
data, and that is not an error but a different reading. A member records
it; a stream is told it; neither is guessed from the usual columns.

The WYLBUR format is as `wylbur.py` and `wylbur.cls` in the tools
repository describe it, after G. Postpischil's (z"l) WDCOM and
compression routines in @SERVICE (CBT tape file 860). The test suite
checks the implementation against that encoder in both of the format's
number forms, so the two are held to each other rather than to one
reading of the format.

Each library format says what it **cannot represent** -- a tar carries no
statistics, record format or code page -- so that a caller about to write
can say what will be lost instead of inventing values. For a
concatenation that is the union over its parts, named part by part.

**A shared package may be written with only one caller ready** (Shmuel,
27 December 2026); the mantra is "plan ahead". Waiting for a second caller
means the first one has already been built around a private interface, and
the package then has to be cut out of it. So where it is clear how the
function divides -- PDS simulation, code page conversion, record I/O -- it is
a package from the start, written for the callers it will have, and the rule
of three serves only where that division is not yet clear. What is still not
wanted is an abstraction over three applications that do different things,
invented before anyone needs it.

| Candidate | Who might use it | State |
|---|---|---|
| PDS simulation | DCF, ISPF, Wylbur | Strongest candidate; see below |
| Code page conversion | all three | Section 2 already makes it one service |
| Unicode services | all three | Section 3; the comparison question is shared |
| Record I/O (RECFM, LRECL, line ends) | all three | **Written**, 28 December 2026: `recordio/`, with the PDS as its first caller |
| Diagnostics: an exception's whole text, past the 200 characters a message holds | all three | **Written**, 28 December 2026: `diagnostics/`, compiled into every project |
| Execution services (submit, host commands) | ISPF, Wylbur, perhaps DCF | See 4.3 |
| `Lines` (insert, delete, replace, append) | ISPF and Wylbur, in their shared workspace; DCF, for the lines `.WF` writes | **Written**, 30 December 2026: `lines/`, the sequence only -- whether an editing history joins it is dcf/design.md section 1.7's open question, which the editors answer. Where line operations belong, not the PDS; see 4.2 |

**PDS simulation** is more than a directory of files. It carries the directory
entry itself: ISPF keeps member statistics there (Shmuel, 27 December 2026),
and there is the separate question of member generations. Both belong to the
data model, which is settled before the interface, not after: a project that
has already assumed a plain file per member cannot be given generations later
without changing its own code. Open: whether generations are kept as the
original does, what a statistics-less member reports, and what happens to
statistics a PC editor cannot maintain.

#### The data model

Written 27 December 2026 against issue 1. A project that has assumed a plain
file per member cannot be given generations later without changing its own
code, so this is settled first, and these are the parts that follow from what
is already decided. The questions it cannot settle are listed at the end, and
are marked in the issue as needing a decision.

**Note, 28 December 2026: the library format Shmuel specified is one byte
stream** -- the file system holds an entry for the library and none for any
member; inside the stream are the library's metadata, the library's own
directory (name, pointer, user data, attributes per entry) and the remaining
clusters, holding the members and the free space. That structure is written
down in [pds/REQUIREMENTS.md](pds/REQUIREMENTS.md), "What a library is: its
structure", with the gap between it and the code below it. What follows in
this section is the decision that produced the form now built, which is a
working form and not that structure; which of the two is the library, and
whether both exist, is not settled here.

**The members are files of the file system, and a directory names them.**
Part for part: a partitioned data set is a directory and its members, and a
file system is built the same way, so each member becomes a file and the
file system's directory carries the member names. A directory contains
nothing itself -- it names things and says where they are -- which is why
the rest of what a PDS directory entry holds has to be written down
explicitly, in the entry file described next. The alternative, one container
file holding every member, buys compaction and nothing else: it
would put our own format between the user and every tool on the machine, and a
member could not be opened by anything but us. A directory loses the 8-octet
name limit, which is a loss worth having, and it costs the directory entry,
which is why the entry is kept explicitly.

**The directory entry is a file of its own**, one per library, holding what the
file system does not: the member statistics ISPF keeps, the record format and
length, the code page, and whatever generations turn out to be. It is a text
file, in the project's own format, so that a user can read and repair it, and
it is rewritten whole rather than updated in place: a directory that is
half-written is a library nobody can open.

**Where the statistics live is ours to decide** (Shmuel, 27 December 2026:
"how to store member statistics is a design decision"), and the decision is
the entry file above, for reasons of portability rather than taste: it works
on every platform in 5.1 alike, it survives a library copied with the
platform's own tools as long as the whole directory goes, a user can read and
repair it, and it needs nothing of the file system beyond ordinary files --
which matters where there are no symlinks and, on FAT32, no attributes worth
the name.

**Extended attributes, which he raised in the same breath** ("whether to
exploit extended attributes where they're supported"): worth exploiting, but
not as the store.

**Support is a property of the file system, not of the platform.** On Linux
ext2, ext3, ext4, XFS, Btrfs, JFS, ZFS, F2FS, UBIFS and others carry extended
attributes, in the `user.` namespace for anything that is not the kernel's
own; `tmpfs` does for `user.` attributes on current kernels, and `vfat`,
`exfat` and `ntfs3` mounted for interchange carry none -- so the same Linux
system both has them and has not, depending on where a library sits. The same
holds elsewhere: OS/2 and ArcaOS have them on JFS and HPFS but not on FAT or
FAT32; the BSDs have them on UFS2 and ZFS, FreeBSD in its own namespaces;
macOS has them on APFS and HFS+; Windows has alternate data streams on NTFS
and nothing on FAT32 or exFAT. So the package never decides this from the
platform it was built for -- and it does not ask the file system either,
because there is nothing to ask (Shmuel, 27 December 2026: "why the dummy
write? extract the EA; not present and not defined have the same
consequence"). For a reader, an attribute that is not there and a file system
that cannot hold one come to the same thing, nothing to use, so the read
itself is the test and both answer alike. Only a write can tell the
difference, and it reports whether it got through. Nothing probes by writing a
file: opening a library for reading writes nothing at all.

Where they do exist, they are still lost by the ordinary ways a file travels:
a copy to a FAT32 stick keeps none of them, most archive formats drop them
unless asked (GNU `tar` needs `--xattrs`, `zip` does not carry them at all),
and a file sent through mail or a web form arrives bare. A store that
vanishes when a member is e-mailed is not a store, which is why the entry
file is the store wherever the library lives.

So they are used for the one thing the entry file cannot do: **a member
carried on its own**, away from its library, where the entry file does not
travel with it. Where the file system carries them, the package also writes a
member's statistics, record format and code page into that member's own
extended attributes, and reads them when a loose file is brought into a
library -- which turns "a file copied in has no statistics" into "a file
copied in keeps what it knew". The entry file stays authoritative where the
two disagree, because it is the one a user can see and fix, and the
disagreement is reported rather than resolved silently. Which platforms are
taught to read and write them, and in what order, follows 5.1; a file system
without them loses nothing a library on it has today. The access itself
belongs behind the operating-system layer, which is also where the run-time
test for support lives, so no caller
knows which of the three shapes it is talking to.

**What a directory entry carries, per member:**

| Field | From | Notes |
|---|---|---|
| Name | The file name | Case as the user gave it; see below |
| Version, modification level | ISPF statistics | |
| Created, last changed (date and time) | ISPF statistics | |
| Current, initial and modified line counts | ISPF statistics | |
| Userid | ISPF statistics | The PC user, where there is one |
| RECFM, LRECL, BLKSIZE | Section 2 | BLKSIZE is recorded, never enforced |
| Code page | Section 2 | Kept per member, since section 2 keeps it per file |
| Alias of | PDS directory | An alias names its true member |

**Case.** A member name is recorded as the user gave it and matched without
regard to case, because the deployment target's file system is unknown
(PERSONAL-RULES: do not assume case-insensitive lookup) and JFS and FAT32 both
fold case. Two members whose names differ only in case are therefore the same
member, and creating the second is an error that names both.

**A member with no statistics** is not an error: it is what a file copied into
the library from outside looks like. It reports blanks where ISPF would report
statistics, as a PDS without SPF statistics does, and acquires them when it is
first edited. Nothing is invented: a created date is never guessed from the
file system's timestamp, because the file system's timestamp is when the file
arrived, not when the member was created.

**Statistics a PC editor cannot maintain** are recorded as unknown rather than
as zero. A count of lines modified means nothing after a change made by another
program, and a zero there would be a lie a user cannot tell from a fact.

**The interface.** One package, with the operations the three projects need:
open a library, list it, read a member, write a member, rename, delete, alias,
and read or set statistics. Reading and writing records goes through the record
I/O service of this section, so RECFM and LRECL are handled in one place, and
the code page conversion service handles the octets.

**Concurrency.** ENQ has no equivalent here, so the package locks: a member
being written is locked for the write, and a library whose directory is being
rewritten is locked for that. A lock that cannot be taken is reported with the
name of the library or member and what holds it, never waited on silently.

**Generations are kept, and are built in from the start.** Decided by Claude
from his standing rules, 27 December 2026, and subject to his correction: the
rule for this repository is to design clean rather than leave a mess to clear
up, and this section's own reason for settling the data model first is that
generations cannot be added later without changing every caller. Deferring
them would also drop a requirement of the original to save work now, which
needs his permission, not mine.

How they work: a member's generations are numbered relative to the current
one, 0 for current and negative backwards, as z/OS numbers them. The library
records how many it keeps, nothing is kept for a library whose limit is zero,
and a member list shows what exists. Where they live is the directory entry's
business, not the caller's: a generation is reached through the package, never
by naming a file, so the layout on disk can change without touching a caller.
What is not promised is the original's physical organization -- GDGs, a
maximum, and the rules for rolling off are inventory entries to write, not
behavior to guess at here.

**Both answered, 27 December 2026** (issue 1). He asked what
these two were, which was fair: neither was stated plainly enough to act on.
Restated and then settled by him, both turned out to be design, not scope.

1. **Carrying a library about as one object -- answered, and it was never a
   scope question** (Shmuel, 27 December 2026): "archives are archives; who
   creates them is irrelevant. This is a use case for subclassing." I had
   split the question by who wrote the format -- a `tar` or `zip` the platform
   already makes, against an IEBCOPY unload data set from z/OS -- and asked
   whether z/OS interchange was in scope. That is the wrong axis. What every
   one of them is, is a file holding a set of named members with their
   attributes.

   So: **an abstract archive class**, with one subclass per format. The class
   settles what an archive does -- open, list the members, read one, write
   one, close, and say what it cannot represent -- and each subclass knows
   only its own format: `tar`, `zip`, an IEBCOPY unload data set, a TSO
   `TRANSMIT` (XMIT) file, an AWS tape image. A new format is a new subclass
   and nothing else changes; no format is privileged, and none has to be
   written before the others. The rest of the system sees only the abstract
   class, so an export is "write this library to that archive" whatever the
   archive turns out to be, and the library itself stays a directory.

   **Code pages across that boundary** follow his second note of the same
   day, taken as the design: a **default code page for external files**, which
   an installation sets and a caller may override; a way to **name a code page
   with the archive**, since the archive as a whole is usually in one; and a
   way to **assign a code page to an individual member of a simulated PDS**,
   for the archive that mixes them. The member's code page belongs in the
   directory entry, which 4.1 already keeps as a file of its own, so a member
   read later is read in the page it was written in. A member whose page is
   not recorded is read in the default, and that it was the default and not a
   recorded value is itself recorded, so a later correction knows what it is
   correcting. An archive format that cannot carry a code page at all says so
   through the class's "what it cannot represent", rather than guessing.
2. **A concatenation whose parts are in different code pages** -- a design
   decision, and here it is. Mixing is allowed: a concatenation is a search
   order over libraries, and nothing about it requires the parts to agree.
   Each member is read through the code page service of 4.1 and delivered in
   the caller's code page, so a member found in an 8859-1 library and one
   found in a 1047 library reach the caller alike; a octet with no mapping is
   reported by the service, naming the member, its library and the offset, and
   is not silently replaced. A member's record attributes come from the
   library it was found in, not from the first part of the concatenation,
   because the attributes describe the file that was opened. The case where
   two parts hold the same member name is unchanged: the first part wins, as
   on z/OS.

### 4.2 Workspace: one for the editors, open for DCF

DCF needs an internal workspace, "but it is not clear that there is much
overlap with what the editors require" (Shmuel, 27 December 2026). A document
processor's workspace holds what it is formatting: symbols, macro text, pending
output, the state of a page. An editor's workspace holds the data being edited,
its undo history and its pending prefix commands. The order of work is
therefore: write each requirement down separately, then look for primitives
they share. No common workspace abstraction is adopted before that comparison.

**The editors share one workspace** (Shmuel, 28 December 2026: "workspace
needed for both ispf and wylbur, but still need space management for
added/deleted/replaced members"). So for ISPF and Wylbur the question of this
section is settled: one workspace package serves both, and it is written for
those two callers.

**DCF does not join them, and shares a line sequence instead** (Shmuel, 29
December 2026: "the workspace is the heart and soul of the design", which made
DCF's workspace a thing to design rather than a thing to compare). The
comparison this section asked for is `dcf/design.md` section 1.7, and its
result is that the two have no shared abstraction that is not an empty word:
the editors' workspace holds the lines being edited, with undo and sequence
numbers, and lives as long as the session; DCF's holds the state of a
formatting, has no undo because a pass is repeated from the source rather than
undone, and is mostly emptied at each pass boundary. What they share is one
part -- an ordered sequence of lines with insert, delete, replace and append
-- which the editors' workspace is built on and which DCF uses for the lines
`.WF` writes and for a source read from one. So the shared package is
`Lines`, with two callers ready, and not `Workspace`.

His sentence also keeps the library's half of the work in view: a workspace
holding lines does not relieve the simulated PDS of space management for
members added, deleted and replaced. The two are separate pieces of work and
both are needed.

**Line operations are a workspace's, not the library's** (Shmuel, 28 December
2026: "Operations on lines [are] needed for workspaces but they need not be
[in the] simulated pds"). Inserting, deleting and replacing lines, and
renumbering after them, are what an editing session does to the data it holds;
the simulated PDS hands over a member's octets and takes new octets back, and
its own operations are at the member level -- add, delete, replace a member,
and reuse the space. This settles where that structure goes without settling
4.2's question: the editors need it, and whether DCF's workspace shares any of
it is still to be compared.

It also places the two kinds of number (pds/REQUIREMENTS.md). A physical line
number is the workspace's, being position in the workspace as it stands; a
sequence number is the member's, read from what was stored and written back
when the workspace is saved. Neither is ever worked out from the other.

### 4.3 Execution services

Two requirements, both from Shmuel, 27 December 2026.

1. **Generalize "submit".** Not on the critical path (Shmuel, 27 December
   2026): no project waits on this, and the command half of this section is
   what a working environment needs first.
   The known targets are a job submitted to Hercules
   running in another process, and a Linux process running bash. The interface
   is designed for those two and kept open, not for a list of targets nobody
   has yet needed. What it must settle: how the target is named, how work is
   dispatched, how completion is known, how the running job is controlled, and
   where its output goes.

   **Neither dispatch is an open question** (Shmuel, 27 December 2026): both
   mechanisms are documented, so this section designs an interface over two
   known ones rather than researching either.

   *Hercules.* A card reader defined with `sockdev` listens on a TCP port, and
   a job is submitted by connecting to it and writing the JCL as lines of
   text; Hercules pads or truncates to 80 columns, translates from ASCII and
   signals end of file. The configuration statement, from the hercules-390
   list:

   ```
   000C    3505    localhost:3505 sockdev autopad trunc ascii eof
   ```

   Stephen Dennis (19 August 2026) describes the practice in one line -- MVS
   3.8j under TK5, "IPL'd unattended; jobs submitted through the sockdev card
   reader" -- and David Trout (Fish, 31 March 2023) confirms that socket
   printers are the same facility, his HercPrt being the client for the
   printer side, with the punch the one device that had no socket support.
   So: output comes back through the socket-attached printer, and the punch
   is read as a file, as Vince Coen does (1 April 2023) when he wants the
   punch output on Linux.

   *A bash script.* Running one asynchronously is ordinary documented shell
   and POSIX practice -- the shell's own job control and `$!` for the child's
   id, `wait` for completion and its status, or `fork`/`exec` and `waitpid`
   from a program -- and ooRexx reaches it through `ADDRESS ... WITH`.

   What is left is our design: one naming scheme covering both, where the
   output of each is put, and how a job is cancelled.
2. **Generalize option 6 and the TSO command to the host environment, with
   capture of output.** This is ISPF's, and is specified in ispf.md; it is
   listed here because Wylbur needs the same service and the capture mechanism
   (ooRexx `ADDRESS ... WITH`) is already the framework's answer for both.

   **Specified, 30 December 2026: [exec/REQUIREMENTS.md](exec/REQUIREMENTS.md)**
   -- what the service must do, what it is not, and the four questions
   `ispf/ispf.md` lists as settled with it. Where they stand:

   * **The three standard streams are the invoker's** (Shmuel, 30 December
     2026: "up to the invoker; the command uses the stdin, stdout and stderr
     that the shell gives it"). The service routes nothing: it takes the
     streams as parameters, attaches nothing of its own, and reports what the
     host did. Capture is a caller handing over a destination, which is what
     ISPF's log and Rexx's `ADDRESS ... WITH` each do.
   * **What a command that reads from the terminal gets is not this service's
     question** (same day: "This is DCF, not ISPF"), and it is struck out
     here rather than restated: a program that reads from a terminal answers
     for itself, in its own document.
   * **The return code** is the process's own exit status, with a signal
     reported as a signal and not as 128 + N; what is open is only where the
     second datum goes in a dialog variable, `&LASTCC` holding one integer.
   * **The neutral name for the host environment is open** and is Shmuel's:
     `TSO` and `TSOCMD` keep their names for compatibility, and the word a
     user types on a PC -- which is also the Rexx host environment a macro
     issues commands to -- is still to be chosen.

## 5. Decided since the outline

### 5.1 Platforms

Linux, then macOS, then Windows, then BSD.
ArcaOS is deferred unless and until it has ooRexx 5.3 or an equivalent.

The ooRexx 5.3 beta already has packages for all four. Keep calls to the
operating system in one place from the start.

#### Ports: rules for contributors

A port to a platform outside that list is welcome, and these are the terms
(Shmuel, 27 December 2026).

1. **The order does not change for a port.** Linux, macOS, Windows and BSD
   are what the projects are built and tested on. A port rides along; it
   never becomes a reason to hold up those four, and no release waits for
   one.
2. **A port goes in the operating-system layer, not through the code.** The
   rule above -- keep calls to the operating system in one place -- is what
   makes a port possible. Add an implementation of that layer for the
   platform. A patch that scatters conditional compilation through the
   editor, the formatter or the dialog manager is refused, however small;
   if the layer is the wrong shape for your platform, say so and we fix the
   layer.
3. **Same behavior, or documented difference.** A port changes no command,
   no syntax, no message and no file format. Where the platform truly
   cannot do what the specification says, document the difference in the
   inventory (section 6, rule 2) rather than quietly doing something else.
   A file written on one platform must read identically on another: code
   pages, line ends, record length and the octet-for-octet write-back of
   section 2 hold everywhere.
4. **The test suite must pass.** A port that does not run the tests is not
   a port. A test that cannot apply is skipped by name, with the reason
   written down; a test that fails is a bug, not a platform quirk.
5. **Say who tests it.** A port is worth more with someone who builds it
   and runs the tests on the platform, so name that person if there is
   one. A port with nobody testing it is still kept: it is marked as
   untested on the platform, with the last release known to work, and it
   waits there for whoever next wants that platform. What is not done is
   claiming it works. Nothing is taken out of the four for a port, and
   nothing is taken out for lack of a tester.
6. **Toolchain is the porter's problem.** The projects are built with GNAT
   and ooRexx. Where a platform lacks them, or lacks a current enough
   ooRexx, the port waits for them -- which is why ArcaOS is deferred, not
   refused. Do not propose a second implementation language to get around a
   missing compiler.
7. **The license and the clean room apply to porters too.** MIT, no GPL 3
   (section 6, rule 1), and no vendor source, macros, panels, messages or
   help text in a port any more than in the first implementation. Record
   what you had seen, as section 5.2 asks of everyone.
8. **Send a port as its own commits.** A port is not mixed with a feature,
   a fix or a reorganization, so that it can be reviewed, and reverted, on
   its own.

### 5.2 Clean-room implementation

- *Specification:* written from published manuals and observed behavior, in
  our own words, with the manual and page for each item.
- *Implementation:* written from the specification alone. Whoever writes the
  code for a part must not have seen the original's source for that part. An
  AI session that writes code gets only the specification.
- *Questions* go back to the specification in writing, and are kept.
- No vendor source, macros, panels, messages or help text, in the code or in
  the specification. Command and service names are kept for compatibility.
- *Record* who worked on which side of each part, and what they had seen.
- *Limit:* what an AI was trained on can't be known, so a new session is not
  proof of a clean room. Compare suspicious code with published source, and
  get legal advice before relying on this.
- *Scope:* this is about code somebody holds the rights to. **Public-domain
  code raises no clean-room question**, and these rules say nothing against
  reading it. The reason to be careful with any other implementation's source,
  whoever owns it, is premature binding, which is section 8, rule 0g, and a
  different matter from this one.

## 6. Other rules

1. **License: MIT (decided).** No GPL
   code goes into these projects, and nothing under GPL version 3 is used in them:
   "GPL3 delenda est". Compilers are the exception (decided): use the available
   toolchain. GCC and GNAT are under GPL 3, but their run-time exception leaves the
   programs they build free of it.
2. **Inventory before code.** For each facility, record its behavior, its
   interface, the manual and page, and whether ours is the same, different or
   omitted.
3. **Document every difference.**
4. **All code is reviewed (decided),** whether written by hand or by an AI.
   Volunteers are welcome to write code by hand. AI-written code is marked as
   such and checked against more than tests the same AI wrote.

## 7. Areas of exploration

Open questions that affect more than one project. Nothing here is decided.

### 7.1 Units, matching and replacement

**Decided (Shmuel, 25 December 2026): a column is always a cluster.** There is no
option, no setting and no operand that makes a column number mean anything else.
Section 3 fixes the record length in code points, and a line count counts lines.
Between them these settle the numbers a command carries: no command has to be told
which unit it means.

The options worth exploring, in the manner of `FIND 'foo' GRAPHEME`, control two
other things (Shmuel, 25 December 2026):

1. **What constitutes a string match.** Whether a base letter matches the same
   letter carrying points or cantillation marks, whether two spellings that
   normalize alike match each other, and whether a hit may begin in the middle of
   a cluster.
2. **What gets replaced.** When CHANGE acts on such a match, whether it replaces
   the code points matched or the whole cluster -- whether changing a base letter
   keeps the marks that sat on it or takes them with it.

The two are separate, and a command may well want them set apart: matching
loosely to find a word however it is pointed, while replacing exactly, so that
nothing the user did not search for is lost. FIND needs the first alone; CHANGE
needs both.

- Naming: ISPF's FIND takes CHARS for "match anywhere", so an option cannot be
  CHAR or CHARS. GRAPHEME, CODEPOINT and COLUMN are free.
- The first of the two is the comparison bullet in section 3 under another name,
  and the answers must agree with SORT's.
- **Profile settings are doubted** (Shmuel, 25 December 2026). A mode that changes
  what a command matches or replaces is hidden state: the same command does
  different things in two sessions, and a macro cannot tell which. Prefer a fixed
  rule, or an operand that is visible where it is used.

### 7.2 A NORMALIZE command

Section 3 says normalization is never applied without being asked for. A command
is the obvious way to ask. Open:

- The forms offered. NFC and NFD are the candidates; NFKC and NFKD change
  characters and may not belong in an editor at all.
- What it acts on: a line range, a column range, a found string, the whole
  member.
- What it reports: lines changed, and clusters whose length in code points
  changed.
- Nothing of its own about length. A NORMALIZE that lengthens a record is handled
  exactly as a CHANGE that lengthens one (Shmuel, 25 December 2026): whatever
  CHANGE does, NORMALIZE does, and the question belongs to CHANGE.
- Whether FIND and SORT should be able to compare as if normalized without
  altering the data, which is the comparison bullet's question, not this one.
- Whether the reverse is wanted: a report that says what is not in a given form,
  so a user can see the problem before changing anything.

## 8. The development process: rules for contributors

How work is done here, for anyone writing code, specification or
documentation (Shmuel, 27 December 2026). The terms for a port to another
platform are separate, in section 5.1.

0. **The requirement is stored verbatim, with its date, before anything is
   designed from it.** Whoever owns the scope states a requirement once; it
   goes into the project's own requirements file as given -- the words, the
   order, the list -- with the date and time it was given, before a line of
   specification is written from it. A design decision then cites the
   requirement line it serves, and a requirement that nothing serves is
   listed as unbuilt, not quietly dropped.

   This rule was added on 28 December 2026, after the opposite: the
   simulated PDS was designed as a directory of files, which leaves two
   lines of the requirement of 24 December -- "space reuse" and "data
   structure for deleting/inserting/replacing" -- with nothing underneath
   them, and the requirements file then recorded that requirement under the
   wrong date, from memory rather than from the text. The requirement said
   "design a library format"; a directory of files is not a format.

0a. **Look for the best solution, not the most familiar one** (Shmuel,
   28 December 2026). A design starts from what the program actually does --
   how large the data is, what is read and how often, what is written and
   when -- and the structure follows from that. A structure that comes to
   mind first because it is famous is a candidate, not an answer: say what it
   would cost here, beside the others, and choose on the costs. Where a
   familiar structure is chosen, the specification says which of the facts
   above made it the right one.

   This rule was added after the library directory was first specified as a
   chain of clusters to be searched from one end, and then as one sorted
   stream read whole and rewritten from the insertion point: both of them
   linear, and neither reasoned to. What the access asks for is a lookup that
   reads a few clusters, a listing in name order, a statistics rewrite that
   touches one cluster, and an insertion that writes one -- which is an
   ordered, paged directory whose clusters split and merge (pds/FORMAT.md 3).
   The familiar answer to avoid was the linear search, not the structure that
   the facts pointed at.

0b. **A challenge to a design choice is a call for analysis** (Shmuel,
   28 December 2026). When the choice is questioned -- "is that the best
   structure?", "X is an obvious category", "Y is not the only option" --
   the answer is neither to defend it nor to replace it with whatever the
   remark seems to favour. Set the candidates out, say what each costs for
   this program, and choose on the costs, saying which fact decided it. A
   remark is evidence that the reasoning was not shown, not an instruction
   to switch.

   Twice in one afternoon the opposite happened on the library directory: a
   chain was replaced by a tree, and then the tree by one sorted stream, each
   time by reading a one-line remark as a verdict. Both replacements were
   linear searches, which was the thing the remark was against.

   The same applies within a category: "B-tree" names a family, and its
   members -- B, B+, B*, prefix B+, B-link -- differ in fanout, in how full a
   node is kept and in what they cost to write. Choosing the family is not
   choosing the structure (pds/FORMAT.md 3).

0c. **Orthogonality: any instance of foo with any instance of bar**
   (Shmuel, 24 December 2026, "plan for orthogonality", and 28 December 2026,
   "orthogonality is a CS principle. support any instance of foo with any
   instance of bar").

   Where a facility has two independent things in it, **every** pairing of
   them works, not the pairings somebody happened to try. Features are
   dimensions, not a list of cases, and a gap in the grid is a defect even
   when nobody has asked for that square yet.

   The rule caught a real one here. `pdsutil --copy` has two independent
   things: the library being copied, which carries the cluster size of the
   volume it was created on, and the volume the copy is being written to,
   which has a cluster size of its own. Any library with any volume -- and the
   command supported only the diagonal, where the two sizes agree, because it
   carried the source's allocation as a bare number of clusters. A library
   from a 512-octet volume copied onto a 4096-octet one came out claiming 64
   clusters of 4096: eight times the room it was given.

   What makes the whole grid work is to keep the two apart:

     * properties of the object itself -- record length, generations kept,
       reuse policy, directory blocks -- are true wherever it sits, and are
       copied as they stand;
     * anything counted in a unit the surroundings define -- clusters of a
       volume, sectors of a device, a host's code page -- is restated in the
       units of the destination, or left unset with the reason given. Never
       carried as a bare number.

   So the copy now reads the cluster size of the volume it is writing to and
   restates the room the source was given -- its clusters times its cluster
   size -- in that unit, rounding up, which is every square of the grid and
   not merely the diagonal.

0d. **The principle of least astonishment** (Shmuel, 28 December 2026: "What
   about the principal of least astonishment?"). A program does what a person
   reading its name and its arguments would expect, and where it must do
   something else it says so plainly in its own output. The test is not
   whether the behavior is defensible; it is whether a user who has read only
   the command would be surprised by what happened.

   Three things follow for everything here:

     * **Do not change what you were not asked to change.** A library that
       already exists is somebody's: its record length, the generations it
       keeps, how it reuses space and how much space it has were decided about
       it, and a command that writes members into it does not touch those.
       Only a library the command itself created has nothing of its own yet.
     * **When a command does more than its name says, the output says it.**
       `--copy` into a library that already holds members merges, as the
       original's own utility does, so it reports what it added and what it
       replaced rather than leaving a user to find out from a listing.
     * **Where the original's behavior would surprise a user of this program,
       keep the behavior and say what it is**; where it is ours to choose, the
       unsurprising choice wins. A difference either way is documented twice,
       as rule 8.2 requires -- in the inventory, and where the user meets it.

   Both faults this rule caught in `pdsutil --copy` on the day it was written:
   a copy took the source's record length and generation count even into a
   library that already had its own, and a merge reported only a total.

0e. **A command that fails changes nothing.** Whatever stops it -- out of
   space, a directory full, a member that cannot be read, a field refused --
   what it was writing to is as it was, and there is nothing half finished
   anywhere for somebody to find later. This is the other half of rule 0d: a
   program that leaves a half-built library behind has astonished its user at
   the worst possible moment.

   Two mechanisms carry it, and no third is needed:

     * **one member at a time**: a write that cannot be completed writes
       nothing, which `Add_Member` and `Replace_Member` already promise;
     * **a whole library at a time, where that costs nothing**: `--copy`
       into a library that is not there yet builds it in a staging library
       beside the target (`<target>.staging`) and renames it into place at
       the end. There is no library to copy, so the guarantee is free.
     * **the room for all of it, before any of it**: `--copy` into a library
       that IS there writes into it directly and finds the room for every
       member first, so the failure such a copy actually meets -- not enough
       room -- happens while nothing has been written. Each member then lands
       whole or not at all, and the report says which ones landed. Staging
       this would mean copying somebody's whole library to add a few members
       to it, which is why it does not (Shmuel, 28 December 2026: "refactor
       so library copy is not necessary").
     * **a structure that cannot be left halfway**: where a command's work
       was a chain of renames, the answer is not to stage the chain but to
       get rid of it. Generations are numbered by when they were made, so a
       push is one rename and a recovery is two, each undoing itself on
       failure. A command with nothing to shift needs nothing to stage. A merge is built on a copy of what is there, so the
       library itself is untouched until the swap; a staging library already
       in the way is reported, never reused, since it is either another run or
       the remains of an interrupted one, and that is for a person to look at.
       A directory the command itself created goes with the failure.

   Said in a test, not only here: `tests/pds/t-commands.rex` makes a copy run
   out of space in the middle, into a new library and into one that already
   holds a member, and checks that nothing is left of the first and nothing
   is changed in the second.

0f. **Design drives implementation; implementation does not drive design**
   (Shmuel, 28 December 2026, in those words). What the code happens to have
   today is never a reason for what the design should be. Where an argument
   about design rests on a fact about the state of the code -- "this
   interface has no such operation", "nothing calls it yet", "no format does
   that" -- the argument is backwards, and it bakes whatever is unfinished
   into the design as though it were a decision.

   The failure it was written for: asked whether a concatenation should
   support writing, I said no, and gave as a reason that `libraries.ads` has
   no write operation. It had none because writing had not been written yet.
   His answer was "The abstract container class supports write" -- a
   statement about the design, which the code had yet to meet. The right
   reading was the opposite of mine: the gap was work to do, not a boundary.

   So, when a design question is asked: answer it from what the thing IS and
   what the model it simulates does, and then say separately what the code
   would have to gain. A sentence of the form "it cannot, because the code
   does not" is to be struck out and replaced by "it does not yet, and here
   is what that costs".

0g. **A candidate structure is recorded without priority** (Shmuel, 29
   December 2026: "the issue is premature binding rather than IP. The intent
   was to extract a candidate structure without assigning it any priority").
   Looking at how somebody else solved one of these problems -- another
   implementation's source, a paper, a program that does something similar --
   is worth doing, and the risk in it is not that the idea is bad. The risk is
   **premature binding**: the first concrete structure anyone sees becomes the
   one the rest is argued against, and the alternatives are then judged as
   departures from it rather than on their own terms. The earlier it is seen
   the stronger that is, because there is nothing yet to compare it with.

   What makes it safe is order and form, not intention:

   - **The retained artifact is an abstract design** (Shmuel, 29 December
     2026: "when ingesting an existing code base for design ideas, the
     retained artifact should be an abstract design, not, e.g., field widths,
     encoding"). What is written down is the division of the problem: what the
     parts are, what each is responsible for, what passes between them, and
     which decision each part makes. What is **not** written down, at all, is
     anything a machine or an era settled -- field and record widths, encodings
     and code pages, address width, buffer and table sizes, limits on nesting
     or on a count, the layout of a control block, the order of fields. Those
     examples are examples: the test is whether the fact would be the same on
     any machine, and if it would not, it is not retained. An abstract design
     can be read against this project's own constraints; a field width can
     only be copied or ignored.
   - A candidate is written down as **what problem it solved and under what
     constraints**, not as a module list or a diagram. A structure that has
     been drawn has already won.
   - **No candidate is recorded alone.** There is always at least one derived
     from the specification by itself, so that the borrowed one is an entry
     and not the entry.
   - Each is judged against the criteria this project has already stated --
     the operating-system layer, reuse, the clean design of rule 12, what the
     data structures must carry -- and the comparison is recorded, not just
     its outcome. A candidate that was rejected is kept, with the reason.
   - **Sort what is read into specification, design and implementation**
     before judging it, by section 8.2's own test. Address width, code page,
     record format and the like are **implementation** (Shmuel, 29 December
     2026: "the address width and code page for waterloo are implementation,
     not design"), so they are facts about a 1970s machine and say nothing
     for or against the division of the problem that sits above them. An
     earlier draft of this rule had it that such a structure "carries them in
     its bones", which overstated the danger and would have thrown away the
     part worth having: what a candidate offers is its **design**, and that is
     exactly what survives being read on a different machine.
     Where an implementation fact *has* shaped the design -- a division made
     only because a table had to fit in core -- say so and name the fact, which
     is a reason to reject that division here, not a reason not to have looked.
   - Where an AI is reading the candidate: it cannot attest to its own
     freedom from the anchor, so it does not claim to. It states what it
     read, and the rules above do the work.

   This is a separate matter from the clean room (section 5). The clean room
   is about code under somebody's copyright. Public-domain code raises no
   clean-room question at all, and nothing here forbids reading it; rule 0g is
   why the order of reading still matters.

1. **The specification comes first, and stays true.** Code is written from a
   written specification, never from a memory of how the original behaved.
   A change in behavior changes the specification in the same series of
   commits as the code; a specification that no longer describes the program
   is a defect of the same weight as a wrong result.
2. **Questions go back in writing, and are kept.** Where the specification
   is silent or contradicts itself, write the question down and answer it
   there, as section 5.2 asks. Do not settle it in code and leave the next
   reader to infer the decision.

   **A requirement question and a design decision are not the same thing**
   (Shmuel, 27 December 2026), and a specification keeps them under separate
   headings. A requirement question says what the program must do, for whom,
   and what counts as compatible: it is answered by whoever owns the scope,
   and work that truly depends on it waits. A design decision says how a
   stated requirement is met -- the form a command takes, which structure,
   which module owns an interface, what the default is: it is made by whoever
   is writing the part, recorded with its reasoning, and marked as theirs.
   Reporting a design decision as though it blocked the work is a defect of
   the same kind as leaving a requirement question unasked. A design decision
   that changes behavior where a user meets it is a requirement question in
   disguise, and goes back with the options and a recommendation.
3. **One change at a time.** A fix, a feature and a reorganization are three
   contributions, not one. Each is reviewable and revertable on its own.
   Generated files are not committed.
4. **A change arrives with its test.** A contribution that cannot be tested
   says why, in the contribution itself. The suite passes before it is sent,
   and a test that fails is a bug until shown otherwise.
5. **A change arrives with its documentation and its inventory entry.** The
   inventory of section 6, rule 2 -- behavior, interface, the manual and
   page, and whether ours is the same, different or omitted -- is part of
   the work, not a later pass. Every difference from the original is
   documented where a user will meet it.
6. **Everything is reviewed.** By hand or by an AI, as section 6, rule 4
   says; AI-written code is marked as such and is checked against more than
   tests the same AI wrote. An AI session that writes code is given the
   specification and not the original's source.
7. **The clean room binds the process, not just the result.** Record who
   worked on which side of each part and what they had seen, as the work is
   done. A record written afterwards from memory is worth little.
8. **Errors name the particulars.** An exception or message says what is
   wrong and in which file, member, line or option value -- "BLKSIZE=7000 is
   not a multiple of LRECL=80" -- and describes the error rather than the
   requirement. Nothing is truncated or dropped silently; an over-length
   line is reported.
9. **Interfaces stay where they were put, and are planned ahead.** Calls to
   the operating system stay in the one place section 5.1 names. A function
   that more than one project will want is a shared package from the start,
   with one caller ready, not a private routine to be extracted later
   (section 4.1): plan ahead, and carve the bird at its joints.
   A new dependency comes with its license and its platform coverage stated,
   and nothing under GPL 3 is used.
10. **Reusable by default.** Routines and methods are written so that
    another part can call them; a program is a thin wrapper over them. Carve
    the bird at its joints rather than generalizing at the third caller.
11. **The data rules are not negotiable in a hurry.** Code pages (section
    2), Unicode (section 3) and the octet-for-octet write-back of an unchanged
    file hold in every contribution, including a quick fix. A contribution
    that cannot keep them is a specification question, not a shortcut.

12. **Design clean; do not wait for the bardak and then clean it up**
    (Shmuel, 27 December 2026). A mess is not a stage of the work that a
    later pass removes: a reorganization costs more than the design did, it
    arrives after other code depends on the wrong shape, and in a clean room
    it may have to be done by someone who cannot see the original. Decide how
    the function divides before writing it, name things once, and put each
    piece where it belongs the first time. Rule 9 is the same rule applied to
    shared packages, and "plan ahead" in section 4.1 is its short form.

13. **A test calls the thing it tests. It does not run a command and read
    the output back** (Shmuel, 30 December 2026: "corollary to Rube Goldberg:
    test harnesses should use methods and routines, not host commands"). The
    rule is not about a language: an ooRexx suite calls the routines of the
    package it tests, an Ada suite is an Ada program calling the packages it
    tests, and a suite for either is written in the language of the thing
    rather than in whatever the harness happens to be. A process belongs in a
    test in exactly one case -- where the command's own interface is the
    subject, its arguments, its exit status, what it writes to a user -- and
    then the process is what is being tested rather than scaffolding around
    it.

    Everything between a test and the routine it is checking can fail, or
    pass, for reasons that have nothing to do with the code. These are the
    failures this project actually had, every one of them from a test that
    went through a command:

      * **A code page conversion ate the test's data.** `t-metrics.rex`
        asserted that a pointed Hebrew word occupies four cells and the
        shipped `fontcheck` answered **14**; an ideograph pair, which is four
        cells, came back **6**. Nothing was wrong with the counting rule or
        its implementation: a command line on Windows is converted to the
        console code page between the shell and the program, so the UTF-8 the
        test meant was not the UTF-8 the program read. The first repair made
        it worse by adding machine -- a `--cells-utf8` option taking hex
        octets, so that the test could spell `d7a9d6b8...` and mean "shin,
        qamats". The test now calls `Cells ("שָׁלוֹם")` and gets 4.
      * **A line end turned a passing computation into a failure.** The same
        suite compared the command's printed `" 3\n"` with the number 3
        through `~strip`, which removes blanks and not a line end, and
        reported `got 3<newline>, wanted 3`. The assertion was right, the
        code was right, and the test failed.
      * **A test failed for a change in prose it had no business reading.**
        `t-settings.rex` held the phrase "was not formatted" from a message
        the command prints. Improving that message to "nothing was formatted"
        failed the settings suite, which tests the four channels a setting
        may come from and nothing about wording.
      * **A whole command existed as scaffolding.** `msgcheck` was written
        for no purpose but to make a sequence of reports for a test to read
        back -- a hundred lines of command, a build entry and an argument
        language, around three calls to `Report`. It is deleted with this
        rule, and the test makes the sequence itself.
      * **A shell rewrote an option's value, and the program recorded a
        path nobody had written.** On 30 December 2026, checking that a
        library chain is the option repeated:

        ```
        $ pscript --show-settings libraries.text=/opt/a libraries.text=/opt/b
        libraries.text=C:/Program Files/Git/opt/a C:/Program Files/Git/opt/b,
            from the command line
        ```

        Nothing is wrong there except the test: the shell was Git Bash, which
        converts an argument that looks like a POSIX path into a Windows one
        before the program sees it, so the chain the program stored was not
        the chain the test named, and `Part` returned exactly what it had been
        given. A test is left asserting what the shell did, and a test whose
        subject is a two-part chain has to be written around a shell's idea of
        what a path is. The special characters are worse than the paths. A
        chain part, an options file or a document name may hold a space, a
        semicolon, an ampersand, a dollar sign, a quotation mark, a backslash
        before a quotation mark, a leading dash or a glob character; every one
        of those means something to a shell, something different in each
        shell, and a test that goes through one is testing the quoting as much
        as the code. The device-description rule that there is no separator
        character in a chain was decided for the same reason, one layer down:
        a colon is a drive letter on Windows, a semicolon a shell
        metacharacter on POSIX, a comma legal in a file name everywhere. A
        test that calls `Set` with the string `/opt/a` passes `/opt/a`, and a
        test that writes a file named `a;b & c$d.opt` and opens it is testing
        the file name, which is the point.
      * **The harness's own language got in the way twice more.** A test
        routine named `lines` was shadowed by ooRexx's built-in `LINES` and
        ended the program with Error 40.4; and parsing a count out of a
        command's output with `count~strip~strip('L','0')` turned "0" into ""
        and raised "Bad arithmetic conversion". Both are artifacts of reading
        text a program printed instead of being handed a value.

    What the rule costs is a test program per language in the build, which is
    why `dcf/tests.gpr` is its own project and `tests/ada/checks.ads` is
    shared. What it buys is that a failing test means the code is wrong.

14. **Changing a specification or an interface is allowed, and it brings
    with it the duty of resolving every dependency; the cost of resolving
    them is part of the cost of the change, and is counted when the change is
    proposed rather than discovered after it is made** (Shmuel, 30 December
    2026: "changing specs is fine but imposes a responsibility to resolve all
    dependencies", and "in evaluating proposed interface changes, the cost of
    resolving dependencies is part of the cost of the proposed change").

    Two different things are being said, and both bind. The first is that
    nothing here is frozen: a specification found wrong is changed, and a
    shared interface found wrong is changed, and "it is already written" is
    not an argument. The second is that whoever changes it owns everything
    that depended on it -- every caller, every test, every document that
    states the old behaviour, and every other project in this repository that
    builds against it. A change left half-resolved is worse than the defect
    it was meant to fix, because the defect was at least described
    truthfully.

    So the cost is counted before the change is proposed, and it is counted
    as part of the change, not as an afterthought to it. An improvement whose
    dependencies cost more than the defect does is not an improvement, and
    "this is better" is not by itself a reason to make it. Where the cost is
    large and the defect small, the answer may be to record the defect in the
    specification and leave the interface alone. That judgement cannot be
    made at all unless the dependencies have been looked up first, which is
    the practical part of this rule: look them up, list them, and put the
    list where the change is proposed.

    A worked example, from the day the rule was given. The diagnostics
    service held the whole text of a diagnostic, and `Text_Of` cleared it on
    being read, so that two reads of one occurrence answered differently --
    the whole text, and then the exception message cut at 200 characters.
    That is a real defect, and the change is one line. The dependencies were
    these: about thirty handlers across `dcf`, `pds` and `diagnostics` that
    call `Text_Of`; `attrset`, which reads the kept text through
    `Whole_Text_Of_Last_Diagnostic` instead; the contract in
    `diagnostics.ads`, which stated the clearing and gave its reason; the
    note in `devices.ads` telling a handler to print `Text_Of (E)`; the
    entry in `docs/INVENTORY.md`, which described the service to a reader who
    has not opened it; four projects whose builds had to be run; and the
    three test programs whose own comments explained the old behaviour. The
    cost was in the documents rather than in the code -- every handler reads
    once and was unaffected -- and that is exactly the part that is missed
    when a change is judged by its diff.

15. **Prevent leakage between projects** (Shmuel, 30 December 2026: "rule:
    prevent leakage between projects", after "YOU ARE CONFLATING DCF WITH
    ISPF. FIX THE PROCESS"). DCF, ISPF and Wylbur are independent -- "Each has
    its own design, code, syntax and schedule, and none waits for another" --
    and a document of one is read by somebody who may know nothing of the
    others. Nothing of one project is to appear in another's documents or
    code.

    What leaks, and what to do instead:

    - **A question.** Where a question turns out to belong to another project,
      MOVE it: strike it where it stood, in one line that says it is not that
      project's, and state it afresh in the other from what THAT project is --
      its parts, its documents, its vocabulary. Not copied, not cross-
      referenced, no "this came from", no pointer back. A question imported
      with another project's framing gets answered by the wrong design.
      (This rule's own occasion: the question of what a command reading from
      the terminal gets was moved from the host command service to DCF with
      its ISPF framing attached, so after the move the two were tangled in
      both directions.)
    - **A name.** An identifier belongs to the project whose manuals define
      it. Writing one for a project without finding it there first is
      fabrication, and a plausible name beside real ones is the worst kind,
      because it reads as checked. `DSMUTTF*`, invented beside the real
      `DSMUTTOC` and `DSMUTWTF`, is the example: the terminal files are
      `DSMTERMI` and `DSMTERMO` (SH35-0070-07), and the fabricated name was
      what held a conflation together.
    - **A mechanism or a term.** The same word means different things in two
      of these programs, and a sequence number is the standing example: in an
      editor it is a position, a key and the thing written back; in DCF it
      only identifies the referent of a message (section 4.2). Before carrying
      a mechanism across, check what the receiving program's own documents say
      the word means there.
    - **A decision.** A decision recorded for one project is not authority in
      another. Where the same question arises in both, it is asked and
      answered in each, and where the answers agree that is a fact worth
      stating in framework.md -- which is where what they share is written
      down, and the only place it may be.

    What is NOT leakage: a shared package used by two projects (section 4.1),
    and a statement in framework.md about what they share. Those are the
    sanctioned channel, and the test of one is that it is written in neither
    project's vocabulary but in the shared package's own.

16. **A capacity limit is not retained by default. Retaining one is
    justified case by case** (Shmuel, 30 December 2026: "rule: when
    reimplementing, do not assume that capacity limits must be retained.
    Justify retaining them on a case by case basis").

    A capacity limit is a number the original refuses past: the length of a
    name, of a value, of a line, of a table, the depth of a nest, the count of
    anything. Reimplementing is not porting the original's arithmetic, so
    neither answer is the default. Each limit is looked at on its own, and the
    question is not "is it in the manual" but **what depends on the number.**

    **Retain one where something real breaks without it**, and say what. The
    standing example is Shmuel's: "relaxing the 8 character limit for set
    symbols in IEUASM would break SysGen" -- the generated code depends on the
    width, so a wider symbol is not a kindness to the user, it is a broken
    system generation. A limit like that is part of what a correct program
    does, however arbitrary the number looks.

    **Drop one that only describes the machine it ran on**: a record length,
    a screen width, a table that was a fixed array because storage was
    allocated once. Nothing depends on those but the original's own storage,
    and this implementation does not have it. DCF has two, both settled this
    way (dcf/design.md section 2.4): the message identifier that is a
    parameter because a 3270 line is 80 columns, and the symbol value refused
    past 256 characters because an input line was 256 characters.

    **The test is dependency, not visibility.** A limit a document can see is
    not thereby kept: a document that names a ten-character macro goes on
    working whether or not eleven are allowed. What matters is whether
    relaxing the number changes the meaning of input that exists -- which it
    can, and that is the case to look for: DCF's macro name limit earns its
    keep because the original resolves `.cecenter this line` as `.ce center
    this line` unless the first characters "form a valid macro name"
    (SH35-0070-07), so a longer name admitted here would re-read a line that
    the original read the other way.

    **Where nothing is found either way, say so and keep the number**, naming
    it as unjustified rather than as a rule. A number nobody can account for
    is a thing to come back to with the first real document, not a decision to
    dress up.

### 8.1 Coordination among volunteers

The clean room makes coordination part of the work: two people on one part,
or one person on both sides of it, undoes the separation that section 5.2
exists for.

- **Say what you are taking, before you start.** Name the part and which side
  of it you are on -- specification or implementation -- in the open, where
  the others can read it. One part has one writer per side at a time.
- **If you have seen the original's source for a part, say so.** That is not
  a disqualification; it decides which side you may take. The record of who
  had seen what is kept as the work is done.
- **Scope, priorities and decisions are Shmuel's** (the README says so). A
  volunteer proposes; a decision that changes behavior, syntax or scope is
  his, and is written down with its date, as the decisions in this file are.
- **A question does not block other work.** Write it where the part is
  specified, answer what you can, and carry on with what does not depend on
  the answer.
- **A part that stalls returns to the pool.** Whoever took it says so, or
  after a long silence anyone may ask and then take it, starting from
  whatever exists. Partial work is handed over rather than discarded: a
  claim does not become a lock on the part.
- **Volunteers may write code by hand** (section 6, rule 4), and are welcome
  to send corrections, test documents and manuals instead of code. Nobody has
  to take a whole project to be useful.
- **Credit is recorded, and an AI is not an author.** Who worked on which
  side of each part is written down. Work done with an AI says so -- "with
  LLM assistance from <release>" -- and the AI is never listed as an author.

### 8.2 Documentation conventions

- **The reference manuals are listed, with where they are and where to get
  them** (Shmuel, 30 December 2026: "Every project should include the link to
  reference manuals: locally as full paths and in github as urls").
  [docs/MANUALS.md](docs/MANUALS.md) is that list: every FORM this project is
  specified from, the file on the machine it is read on, and a URL anyone else
  can fetch it from. A manual joins it in the same change as the first
  citation of it, with the URL checked rather than guessed, and one that
  cannot be reached online is listed saying so. The point is that a reader of
  the repository can get the books: a specification grounded in a manual
  nobody else can find is a specification nobody else can check, and this is
  clean-room work, where the manual is the only thing a contributor is
  entitled to work from.

- **A specification states black-box constraints; the design is a separate
  document** (Shmuel, 29 December 2026: "The specs give black box constraints;
  they are not and should not be design"). A specification says what can be
  observed from outside the program and nothing else: what a command accepts
  and refuses, what a file format holds, what a message carries, what an exit
  status means, what a document or a caller may rely on. It does not say what
  the program is made of -- no classes, no packages, no interfaces, no account
  of what owns which state -- because every one of those is a decision the
  implementer is entitled to make differently, and a constraint that is really
  an internal choice is a constraint nobody can test.

  The design is written down too, in its own document, and it is written
  before the code (rule 0f: design drives implementation). It names the parts,
  says which are abstract, says what holds what, and says what each part's
  interface is. It cites the specification for every constraint it must meet,
  and the specification never cites it back: the dependency runs one way, so
  that the specification stays implementable by someone who has not read the
  design, which is also what rule 6 requires of a session given the
  specification and not the original's source.

  Where the two have been mixed, the design is moved out and the
  specification keeps a pointer to it. The test of a sentence is whether a
  conforming implementation could do otherwise: if it could, the sentence is
  design.
- **Octet, not byte** (Shmuel, 28 December 2026: "use nomenclature octet").
  An octet is eight bits by definition; a byte is whatever a machine
  addresses, and on the machines this work descends from it has been six,
  seven, eight and nine bits. The data these projects carry are counted in
  octets -- a record length, a file size, a tar header field, a code page
  table entry -- so that is the word, in the specification, in the code's
  identifiers and comments, and in what a program prints. "Byte" stays only
  where it names something somebody else named: a vendor's field, a manual's
  wording being cited, an Ada or operating-system identifier.
- **Nothing begins in medias res** (Shmuel, 28 December 2026: "This is not an
  epic; ensure that no documentation begins in medea res"). A file, a section
  or a package specification opens by saying what the thing is and who uses it,
  in its own terms, before any quotation, ruling or argument. A title followed
  by a quotation tells a reader who arrives at that file nothing: the quotation
  is evidence for a decision, and it goes under a heading of its own, after the
  thing it decided has been named. The same holds for a comment: a reference to
  "the text" or "the entry" names which text and which entry the first time it
  is used.
- **Our own words, always.** No vendor text, panels, messages or help text in
  the specification or the documentation, and nothing of SSI's in the Wylbur
  manual. Command and service names are kept for compatibility; what is said
  about them is written here.
- **Cite the manual and the page** for each item of behavior, and for an IBM
  manual give its FORM code. A document that has not been read is named, not
  quoted.
- **Markdown for the engineering documents, LaTeX for the manuals**
  (Shmuel, 28 December 2026: "I can see using md for small documents, but
  isn't latex more suitable for manuals?").

  The specifications, the requirements, the inventory, the build notes and
  the format descriptions stay in Markdown. They are read in the repository,
  diffed line by line and edited in nearly every commit, and nothing has to
  be built to read them.

  A manual is a different document. DCF's, ISPF's and Wylbur's, and the
  library and API reference, are written in LaTeX, because they need what
  Markdown has no answer for: an index with page numbers, cross-references
  the build checks rather than links that rot, numbered and captioned
  figures, tables and examples, command syntax diagrams, a bibliography from
  the project's `.bib`, and a printable document with running heads. They are
  built with **XeLaTeX or LuaLaTeX**, not pdfLaTeX, because the repository is
  UTF-8 and a byline carries Hebrew. HTML comes from `lwarp` or `tex4ht`,
  which is LaTeX's weakest side and the price of the rest.

  **What decides it is extensibility** (Shmuel, 28 December 2026: "DocBook
  would be attractive were it extensible. DCF is attractive because it has
  macros, but CTAN is a rich resource"). A manual for these projects needs
  markup of its own -- a command's syntax, a panel field, a member name, a
  return code, a message identifier -- and the question is whether the author
  can define it:

  | | Can the author define markup? | What comes with it |
  |---|---|---|
  | DocBook | not really: the vocabulary is fixed, and adding to it means a customization layer over the schema and matching work in the stylesheets, in two places, for every output | a good manual vocabulary, several outputs |
  | DITA | yes, by specialization, which is the one answer in this list designed for the purpose: a new element type derives from an existing one and inherits its processing | the same, and the heaviest toolchain of the four |
  | SCRIPT/DCF | yes: macros are the mechanism, and GML's tags are themselves macros, defined in the document or in a library beside it | nothing but what a shop writes, which is the point and the cost |
  | LaTeX | yes: macros, and a package is how they are packaged | CTAN -- indexing, bibliography, syntax diagrams, tables, fonts, written and maintained by others |

  LaTeX is chosen because it is the only one with both: DCF's answer to
  extension, a macro the author writes, and a library the size of CTAN behind
  it. DocBook has the library and not the extension; DCF has the extension
  and no library; DITA has a real answer to both and asks for an XML
  toolchain and the people who know it.

  So the manuals get **a package of their own** -- semantic markup for what a
  mainframe manual actually contains, in the manner of
  [LaTeX-Semantic-Markup](https://github.com/shmuelmetz/LaTeX-Semantic-Markup):
  the markup names the thing (`\member`, `\panelfield`, `\syntaxline`,
  `\returncode`), and how it is set is decided once, in the package, not in
  every manual that mentions one.

  Considered and not chosen for the rest: Sphinx, which gives HTML, PDF, man
  pages and an index from reStructuredText, at the cost of a Python
  toolchain beside the Ada and the ooRexx; and Markdown through pandoc, which
  produces a PDF but still has no index and no checked cross-references.

  **DCF's manual is to be written in SCRIPT/GML and formatted by the DCF
  clone itself**, once the clone can do it: that is the processor's own
  acceptance test and the best demonstration it can have. Until then it is
  LaTeX like the others, and it is migrated rather than duplicated -- two
  sources for one manual is worse than either. The package above is what makes
  that migration tractable: markup that names the thing rather than its
  appearance can be given a GML tag per macro, where markup written as
  formatting could only be re-typed.

- **Numbered sections.** Sections carry numbers so that one document can cite
  another by section ("framework.md section 4.1"), and so a decision can be
  found again. A decision is written with the name and date of whoever made
  it.
- **Every difference from the original is documented twice:** in the
  inventory, and where a user will meet it.
- **UTF-8 in the repository**, and an 8-bit code page wherever UTF-8 is not
  supported, such as a file bound for EBCDIC. Hebrew stays in Hebrew script.
- **Names as their owners write them.** REXX for the IBM dialects and IBM
  documentation, Rexx for the standard and the language family, ooRexx and
  NetRexx for those; product names as the vendor spells them.
- **Examples and test data are invented.** No customer data, no private
  person's data, nothing taken from a real shop's libraries.
- **An error message is documentation too:** rule 8 above governs its
  wording, in the manual as in the code.
