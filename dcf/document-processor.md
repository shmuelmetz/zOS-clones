# SCRIPT/GML document processor

Reorganized by Claude (Opus 5.5), 13 December 2026, from the ChatGPT priming
document, revision 2 (12 December). Shared matters (code pages, languages,
collaborators, license, AI-written code) are in [framework.md](../framework.md).
**Added** and **Changed** mark what differs from the original.

## 1. Purpose

Process IBM SCRIPT/DCF documents and the tag languages built on them, with
Unicode inside and several output formats. It is a document processor, not a
SCRIPT-to-Markdown converter.

**The thrust is mapping existing documents to PDF, text and markup
languages** (Shmuel, 29 December 2026). That is what the program is for and
the measure of whether it works: a document that exists -- a manual, a
specification, a letter, written for SCRIPT/VS and kept because it is still
wanted -- comes out as PDF, as text, and as DocBook or Markdown, with its
structure and its content intact. Driving a printer is not in it (section 9,
AFP), and neither is reproducing any printer's output octet for octet
(section 6, and framework.md's fidelity rule). Where a choice lies between
serving an existing document and serving a hypothetical new one, the existing
document wins.

**Unicode and bidirectional text are requirements of the data structures, not
of the renderers** (Shmuel, 29 December 2026: "the data structures must
accommodate bidi and Unicode"). Text is held as Unicode, in logical order,
with its direction recorded, from input through the document model to the
renderer. A structure that holds a line as octets in visual order cannot be
repaired by the renderer that reads it, and a structure that counts positions
in octets is wrong for every script that needs more than one octet to a
character. What this requires of each structure is
[design.md](design.md) section 2.

## 2. Input

| Layer | Reference |
|---|---|
| DCF control words (SCRIPT/VS Release 4.0) | SH35-0070-07 |
| DCF user-defined tags and macros | SH35-0069-06 |
| GML Starter Set | SH20-9187-06 |
| BookMaster | Manual needed |
| BookManager BUILD | Manual needed |
| **Added:** SCRIPT Mathematical Formula Formatter | S544-3306-00 |
| **Added:** double-octet feature | S544-3795-01 |
| **Added, later and optional:** Waterloo SCRIPT, an alternate base | Manuals of 1979 and 1983 |

**IBM DCF comes first.**

These are related but not identical. Compatibility is explicit, never
approximate, and existing documents are a design constraint.

**Tags** are defined with native control words, as in DCF, and there is no
second tag-definition language. Each standard tag set ships as a library of
such definitions.

**Added:** the dialect is an explicit option, never guessed, and `dcf` by
default (section 2, "The base is DCF").

**The tag set is chosen by the libraries the invocation names** (Shmuel, 29
December 2026: "the choice of gml ss, bm, bm build is not via what the
document explicitly reads in but by what libraries are specified by the
invocation"). The GML Starter Set, BookMaster and BookManager BUILD are
languages, but they are **tag** languages and not dialects of the control-word
language: each is a library of definitions in native control words, so
supporting one consists of building its library (section 7), and which of them
a run has is which library is in the macro chain that the invocation gave
([script-command.md](script-command.md) section 2).

The two halves fit together without overlapping: the **invocation** says which
libraries exist and in what order, and the **document** says when a library is
to be searched, which is the original's own rule for `LIB` -- a search happens
because the document asked for one, and what it finds is whatever the
invocation put there. So one document formats against BookMaster or against a
site's own tag set without being edited, which is the point.

**Added:** facilities the original didn't list, from the control-word reference:

- symbols and substitution (`.SE`, `.SU`, `.DV`)
- macros and libraries (`.DM`, `.EM`, `.MS`, `.LY`)
- conditions and branching (`.IF`, `.TH`, `.EL`, `.AN`, `.OR`, `.GO`, `.CS`)
- imbedded and written files (`.IM`, `.AP`, `.DD`, `.WF`)
- more than one formatting pass
- contents, index, footnotes, floats, keeps, columns, tables, rules, revision
  codes
- hyphenation and spelling
- SCRIPT command options such as `PROFILE`, `SYSVAR`, `FPASSES` and `DEVICE`
  (`FPASSES(n)` is Release 4's generalization of Release 1's `TWOPASS`, which
  it keeps; the two are mutually exclusive and the last given wins. The
  command is [script-command.md](script-command.md))
- `.SY`, which runs system commands: off unless the user turns it on

**Added:** right-to-left text, which Shmuel Metz designed for Waterloo SCRIPT in
1975-76. With Unicode, its direction control words are still accepted, but new
documents need fewer of them:

| Control word | With Unicode |
|---|---|
| `.TD` text direction | Mostly automatic; kept for old documents and exceptions |
| `.JD` justify direction | Still needed, as the base direction |
| `.ID` input direction | Only for old files stored in visual order |
| `.DR`, `REVERSE` output direction | Only for devices that can't reorder text; page and column order still need a setting. Not in the DCF base: it conflicts, see below |

**The base is DCF, with whatever Waterloo syntax does not conflict** (Shmuel,
29 December 2026). So the language the processor accepts is not a choice made
control word by control word: one **dialect** is in force for a whole run, and
the `dcf` dialect has DCF as its base, taking in every Waterloo control word
that DCF does not already use. `.TD`, `.JD` and `.ID` are taken in, because
DCF has none of them. `.DR` is **not**: DCF has `.DR [Define Rule]`
(SH35-0070-07), and a conflict is resolved in favour of the base, so in the
`dcf` dialect `.DR` defines a rule and Waterloo's output direction has no
spelling. A document that uses it is told that the control word belongs to the
other dialect and which option selects it.

**A run-time option could select an alternate base**, and the design allows for
it: the `waterloo` dialect has Waterloo SCRIPT as its base, so `.DR` is output
direction there and whatever DCF syntax does not conflict is taken in instead.
What is never done is resolving a name by guessing which language the document
is in; `dialect=` says so, and it defaults to `dcf`.

Conflicts are therefore a list to be found and recorded rather than a
mechanism: each one is written down here as it is met, with the control word,
what each base means by it, and what the base in force does with it.

**Added:** a way to isolate a phrase, such as a part number inside Hebrew text.

## 3. Characters

- Unicode internally. Input and output code pages are chosen independently.
- Character references by code point (`U+00DF`) or by name (`LATIN SMALL LETTER
  SHARP S`), case-insensitive. How one is written: section 3.1.
- NFC, NFD, NFKC and NFKD are available. **Changed:** none is applied unless
  asked for. The original called NFC a reasonable default for interchange, but
  also asked for the source to be preserved, and NFC can change pointed Hebrew.
- Tag names and identifiers are never normalized silently, and the rules for
  matching them are stated.
- The Unicode version used for names and normalization is documented.

### 3.1 How a character reference is written

His request, 29 December 2026: add or overload a control word for a Unicode
character by name or `U+xxxx` code point. The requirement was already in
section 3; what was missing was the spelling. **It is not a control word, and
the reason is the shape of the problem rather than a shortage of mnemonics.**

A control word begins a line. A character reference is wanted *inside a word*
-- `na&iuml;ve`, a joiner between two letters, a mark on the letter before it
-- so a facility that occupies a line cannot deliver it. The original's only
mechanism that substitutes text where text is being set is symbol
substitution, and it is therefore the mechanism to extend.

**The form is a system symbol, which is the one namespace a document cannot
collide with.** `&$` is reserved to the processor, so no document's own symbol
can be hidden or hide these:

| Written | Means |
|---|---|
| `&$U'05D0'` | the character at that code point, written in hexadecimal, with or without a `U+` prefix |
| `&$N'HEBREW LETTER ALEF'` | the character of that Unicode name |

A quoted operand needs no terminating period, unlike a bare symbol reference,
and a reference stands wherever text may stand: in running text, in a control
word's operand, in a macro, in a tag's attribute value. Nothing new is needed
to give one a name of its own -- `.SE alef = &$U'05D0'` is the existing
`.SE [Set Symbol]`, and `&alef.` then inserts it.

**Which names are accepted**: the Unicode Name property; a Name_Alias, since
the characters most likely to be wanted this way have no Name at all (`U+200D`
is ZERO WIDTH JOINER by name, but `U+000A` is LINE FEED only as an alias); and
the algorithmic names, `CJK UNIFIED IDEOGRAPH-4E00` and `HANGUL SYLLABLE GA`
among them. Matching is the loose matching of UAX #44 (rule UAX44-LM2): case,
whitespace, underscores and medial hyphens ignored, with the hyphen of
`HANGUL JUNGSEONG O-E` kept, as that rule requires. The Unicode version that
supplied the names is the one section 3 already requires to be documented, and
a name is resolved against that version only.

**What is refused, naming the code point and the reason**: a value above
`U+10FFFF`; a surrogate, `U+D800` to `U+DFFF`, which is not a character; a name
that version does not define; and a code point given with digits that are not
hexadecimal. Nothing is substituted for a refused reference and nothing is
guessed -- the same rule the code page service already follows.

**What is inserted is a character, not a glyph**, with every consequence that
carries: a combining mark joins the cluster of the character before it, the
reference counts as the cells of what it produced and not as the length of
what was written, a dictionary lookup normalizes it with the rest of the word,
and a code point no device can render is reported by that device rather than
replaced (device-description.md). A reference is resolved once, where symbols
are substituted, so nothing downstream of substitution knows a reference was
written.

`.UC` is not available for any of this -- it is Underscore and Capitalize --
and `&$CHAR` is not available either, being the list of font-IDs from the
CHARS option of the SCRIPT command.

### 3.2 Three control words for characters and built words

His three, 29 December 2026, and they are adopted as he put them -- three
control words, one function each:

| | Control word | What it does |
|---|---|---|
| 1 | `.CU [Character to Symbol]` | sets a symbol to a character given by code point or name |
| 2 | `.IU [Insert Character]` | inserts a character into the text being formatted, with no break at it |
| 3 | `.BW [Build Word]` | makes one word out of several pieces, each a code point, a name, or a text fragment |

None of `.CU`, `.IU` and `.BW` is used in SH35-0070-07, and neither are `.MW`,
`.CH`, `.CX`, `.UX`, `.NB`, `.WD`, `.SN`, `.CV`, `.IH`, `.NW`, `.WB`, `.WC`,
`.NC`, `.SZ` and `.UL`, should any of these be renamed. `.UC` is Underscore
and Capitalize and `&$CHAR` is the CHARS font-ID list, so neither was
available.

**First a correction.** Section 3.1 says a control word cannot deliver a
character inside a word, because a control word begins a line. That is wrong
about this language. `.CT [Continued Text]` "causes the line given to be
treated as a continuation of the previous text line", and the original says
that "a text word can span input lines if the first line ends with a
continuation character defined with the CONT parameter of the `.DC [Define
Character]` control word or if the second line is given with `.CT`"
(SH35-0070-07). A control word reaches into the middle of a word, and the
third of these is how the original would do it. What section 3.1 establishes
is narrower: the symbol form is needed where a reference sits in running text
that is not being continued, and in operands and attribute values, which no
control word reaches. The two are complements, not rivals.

**A piece**, written the same way in all three:

| Written | Means |
|---|---|
| `U+05D0`, `X'05D0'` | a code point, hexadecimal |
| `N'HEBREW LETTER ALEF'` | a Unicode name, matched as section 3.1 requires |
| `'operate'` | a text fragment |

A text fragment is quoted because an unquoted one could not be told from a
keyword or from a code point. What is refused, and how, is section 3.1's list:
above `U+10FFFF`, a surrogate, an undefined name, non-hexadecimal digits --
each reported with the code point and the reason, with nothing substituted and
nothing guessed.

```
.CU symbol piece
.IU piece
.BW [NOBREAK] piece [piece ...]
```

`.CU` takes one piece and sets the symbol, as `.SE [Set Symbol]` sets a symbol
to text; it is the form to use where a document would otherwise repeat a code
point, and `&symbol.` then inserts the character. `.IU` takes one piece and
appends it to the text being formatted, as a continuation of it, so the
character joins the word in progress rather than starting a new one. `.BW`
takes as many pieces as are given and appends the whole as one word.

**Breaking is two questions, not one.** Within `.BW` the joints between pieces
are never break opportunities: that is what makes the result one word rather
than several, and it takes no parameter. Whether the built word's own letters
may be hyphenated is separate, and they may, by the ordinary rules, unless
NOBREAK is given -- a word assembled from fragments is still a word, and
making every built word unbreakable would turn a long one into the condition
design.md section 2.4 requires to be reported rather than let run on. `.IU`
inserts with no break at the character, which is its point: a joiner, a mark
or a code point that must not be parted from what it attaches to.

**No break means the instruction, not the deletion.** Neither NOBREAK nor
`.IU` removes the break opportunities the engine computed; each records the
source's instruction not to use them, which is the span-marker rule of
design.md section 1.2.3. The opportunities are the engine's own computation,
the instruction is the source's, and the same text built again at another
width, in a table column, or in a macro used again breaks normally.

**One implementation under three control words.** The three differ in one
operand and one destination, so the piece list is read once, by one routine
that returns the characters a piece names, and each control word is a caller
of it: `.CU` assigns, `.IU` appends one, `.BW` appends the whole. That is the
reuse rule of PERSONAL-RULES.md -- carve the bird at its joints -- applied
where it belongs, below the language, so that three control words in the
language cost one piece reader in the program.

## 4. What the model must hold

The constraints on the document model: what it must be able to say, whatever
shape an implementation gives it. How this implementation gives it a shape is
[design.md](design.md).

- The document model holds structure and meaning, device-dependent instructions
  (marked as such) and source positions. It is not DocBook.
- It holds text as Unicode in logical order, with the direction of each
  paragraph and of any span that overrides it (section 1). Positions in text
  are positions in characters, never in octets.
- What a format can't express is reported, not dropped.
- **Changed:** the original put tag processing after control words. Here a tag
  runs a macro made of control words, so the two call each other, and a
  document may rely on that.
- A run holds its state in one **workspace** -- symbols, macro text, pending
  output, the state of what is being composed -- and nothing a document does
  can reach outside it. The parts, what crosses a pass boundary and what the
  editors share are [design.md](design.md) section 1, which answers for DCF the
  comparison framework.md section 4.2 asked for.
- **The formatting environment is saved and restored as the original has it**,
  with one documented departure. `.SA` saves the active and page environments
  and the translate tables; a keep (other than inline), float, running heading,
  running footing, footnote leader, footnote, table or named area saves the
  active environment only; saves are addressed by a last-in-first-out stack or
  by name; `.RE` with nothing saved restores the initial environment, several
  of whose settings come from the logical output device; and a restore that
  changes the column definition or the formatting mode causes a break, as the
  original says it does.

  **Changed:** what is being composed -- the line being filled, the vertical
  position, the column -- is not saved with the environment and is not
  disturbed by a restore. The original saves "many formatting values ... for
  the current line being built" and warns that restoring them while another
  line is being built "might give unexpected results", advising a `.BR` before
  the `.SA` and before the `.RE`. That advice remains correct here; the
  unexpected results cannot occur. Nothing a document could rely on is lost,
  since the original promises nothing in that case.

**The main problem (added).** Control words describe layout; tags describe
meaning. Once a heading tag's macro has run, only spacing and fonts are left. So
the model must record the tag before expanding it, and user-defined tags need a
way to say what they mean. Text and PDF can work from layout alone; DocBook and
Markdown can't.

### Where a block tag ends

His question, 29 December 2026: handling both the `:foo.` / `:efoo.` and the
`:foo.` / `::foo.` forms for block tags. Then: was this a split with an
earlier release, or with Waterloo? **Neither. Both are in this release of
DCF, and they are not two spellings of one thing: one is a delimiter and the
other is a naming convention.**

**The end-tag delimiter is the processor's.** `.DC [Define Character]` GML
"defines delimiters for Generalized Markup Language tags and end-tags", and
"the initial GML tag and end-tag delimiters are a colon (:) and a double-colon
(::), respectively" (SH35-0070-07). The end of the tag itself is a separate
character, the markup/content separator, set with the MCS parameter. So a
processor must:

  * recognize a tag at the tag delimiter and an end tag at the end-tag
    delimiter, both as `.DC GML` currently defines them, and both changeable
    while a document runs;
  * **recognize no end tags at all** when `.DC GML` is given a single
    character, which the original states in those terms: "If only one
    character is specified, it is taken to be the GML tag delimiter, and GML
    end-tags are not recognized";
  * refuse a delimiter the original refuses -- a blank, a period, an
    ampersand, or any character valid in a tag name -- naming the character
    and which of those it is.

**The `e` prefix is a tag set's own convention, not a form the processor
knows.** `:efoo.` is an ordinary tag whose name happens to begin with `e`,
which is why the original can associate its own application processing
function and its own attribute-scanning rules with it, separately from the
tag it ends (`.AA [Associate APF]`, whose two rule lists are "for scanning
start tags" and "for scanning end tags"). A processor therefore neither looks
for an `e` nor strips one: a library that spells its end tags that way defines
them as tags, and what they mean is the library's statement. Nothing is
declared to the processor, and a document may use both -- the delimiter form
and a tag set's named end tags -- in the same file, since they are different
mechanisms.

What a processor owes either way: for every tag it meets, whether it opens an
element, closes one, or stands alone; the innermost open element of that name
closed by an end; and an end that matches no open element reported, naming the
tag and what is open instead. The element's extent is observable in the output
-- a tagged PDF and a DocBook element have a start and an end -- so this is
not a diagnostic nicety.

### Retaining tags, so that rendering can consider semantics

His requirement, 27 December 2026. The mechanism that answers the problem
above, stated so that no part of the processor may quietly lose it.

**Every unit in the document model carries the tag context that produced it**:
the tag's name as the source spells it, its attributes with their values, its
nesting within the enclosing tags, and the source position -- file or member,
line, column. A tag is recorded *before* its macro runs, so expansion adds to
the record rather than replacing it, and the control words a macro generates
are children of the tag, not orphans.

**Nothing is normalized away.** A tag name no part of the program recognizes is
kept verbatim, with its attributes, and is passed to the renderer as an unknown
tag rather than dropped or folded into a known one: preserving semantic
integrity is the rule, and where a target cannot hold something faithfully the
processor says so instead of altering it (PERSONAL-RULES). The same holds for
case, for attribute order, and for whitespace a tag declares significant.

**A user-defined tag says what it means.** A tag definition may declare a
semantic category -- that this tag is a heading at some level, a list, a list
item, a term, a definition, an example, a quotation, a note, a cross-reference,
an index entry -- and the declaration travels with the tag. A tag that declares
nothing is still carried; it simply reaches the renderer without a category,
which is honest about what is known.

**What each renderer does with it:**

| Format | Use of the tag record |
|---|---|
| Text | Ignores it, except in diagnostics |
| PDF | Structure tags, so the PDF carries the document's own structure rather than only its appearance, with the reading order the tags give |
| DocBook | Chooses the element from the tag and its category, not from the layout the macro produced |
| Markdown | Chooses the construct, and reports what Markdown cannot hold (section 5) rather than silently flattening it |

**Diagnostics use it too.** An error names the tag, its attributes and where it
came from, as framework.md section 8, rule 8 requires: the file or member, the
line and the column, and the tag that was open at the time. A macro several
levels deep reports the tag the user wrote, not only the control word that
failed.

**What this costs.** Carrying the record is memory and work on every unit, and
it is paid even when the output is text. It is paid anyway: retro-fitting it
would mean rewriting the model, every macro's expansion and every renderer,
which is the mess the repository's rules exist to avoid.

A logical output device is described by a file, not a table in the program:
[device-description.md](device-description.md).

**The command that runs all this** -- its parameters, where a setting may come
from, the environment variables, and the data structures and classes a run is
made of -- is [script-command.md](script-command.md).

## 5. Output

| Format | Notes |
|---|---|
| Text | Do this first: it is the easiest to compare with real output |
| PDF | Use an existing library |
| DocBook XML | Target 5.2, the current standard; validate against its schema |
| Markdown | Loses the most. **Added:** say which Markdown |

DocBook 5.2 dates from February 2024, and the project released 5.2.1 in March
2026.

DocBook *input* is deferred until the model is mature: 5.x XML first, with 4.x
and SGML considered separately. It must not shape the design.

## 6. Testing (added)

- **Decided:** output is checked by eye (IEBIBALL). Once a result has been
  accepted, save it, so that later changes can be compared with it by program.
- For IBM DCF, compare with the samples printed in the manuals and with any real
  output that turns up.
- Waterloo SCRIPT 3.2 runs under z390. It can check only behavior that
  the manuals show to be the same in both.

  Running it is a test; reading its source is a different act, and the earlier
  draft of this bullet gave the wrong reason for being careful with it
  (Shmuel, 29 December 2026: "clean room has no relevance to public domain
  code. The issue is premature binding rather than IP"). What its source can
  give is a candidate structure, and a candidate is worth having on the terms
  of framework.md section 8, rule 0g: recorded as the problem it solved and
  the constraints it solved it under, never alone, and never as a diagram.
  Its address width, its code page and its record formats are implementation
  (Shmuel, 29 December 2026) and are read as facts about the machine it ran
  on; what is worth reading is the design above them, which is not a 1970s
  thing at all. The
  direction facility in it is Shmuel Metz's own (section 2), so for that part
  the design is available from its designer, which no reading of source
  improves on.

## 7. Order of work

GML Starter Set, BookMaster and BookManager BUILD **are** languages, and
supporting them consists of building their libraries (Shmuel, 29 December
2026). That is what reorders this list, because a library is not program work:
it is definitions in native control words, written by anyone with the manual,
and the only program work it can call for is a control word the base lacks.

So the work is two tracks, not one sequence.

**The program**, in order, each step needing the one before it:

1. DCF control words, symbols and macros, **and the tag mechanism**; text
   output. The mechanism is not a later phase: a tag runs a macro made of
   control words and the two call each other (section 4), so there is no layer
   between them to defer across, and nothing downstream can be written or
   tested without it.
2. Whatever control words the libraries of the other track turn out to need.
   This is not speculative work and cannot be planned in advance: writing a
   library is how the gap is found.
3. PDF.
4. DocBook and Markdown.
5. Formulas, double-octet, and Waterloo SCRIPT as an alternate base
   (section 2).

**The libraries**, in parallel from the moment step 1 runs:

| Library | What it waits on |
|---|---|
| GML Starter Set | nothing: SH20-9187-06 is on hand (section 8) |
| BookMaster | its manual, which the project does not have |
| BookManager BUILD | its manual, which the project does not have |

Three things follow, and they change the order this section used to give.

**A library is the first real test of the thrust.** Mapping existing documents
is what the program is for (section 1), and the documents that exist are
mostly written in these tag languages rather than in bare control words. Until
one library exists, nothing the program does can be shown on a real document.
So one real document formatted as text comes **before** PDF, not after it:
a GML Starter Set document in text is evidence, and a control-word document in
PDF is a demonstration.

**The libraries are the best source of requirements on step 1.** Writing the
GML Starter Set library against SH20-9187-06 says exactly which control words
the base must have and which of them behave as the manual needs. That is worth
more than reading the control-word reference straight through, and it is the
reason step 2 exists as a step rather than as a surprise.

**Two of the three cannot be scheduled at all.** BookMaster and BookManager
BUILD need manuals the project does not have (section 9, "Not a question but a
need"), so they are not behind anything -- they are waiting on a document, and
nothing else waits on them. If a manual turns up, that library starts then,
whatever else is in progress.

Priorities are Shmuel's (framework.md section 8.1); this is the re-evaluation
he asked for, with the reasons, not a decision taken.

## 8. Sources

On IBM's public server, `https://public.dhe.ibm.com/printers/products/os390/`,
checked 27 December 2026. The page itself says the content is publicly
available and the directory traversable by design.

| FORM | Title | Date | Size |
|---|---|---|---|
| SH20-9161-0 | *Document Composition Facility User's Guide* | Jul 1978 | 20M |
| SH35-0050-2 | *Document Composition Facility: Generalized Markup Language Implementation Guide*, Release 3 | Mar 1985 | 15M |
| SH35-0069-3 | *Document Composition Facility: SCRIPT/VS Text Programmer's Guide*, Release 3 | Jun 1986 | 17M |
| GH20-9175-1 | *Document Composition Facility Release 2 Program Summary* | Oct 1979 | 232K |

The file names on the server carry the FORM code and date, as in
`SH20-9161-0_Document_Composition_Facility_Users_Guide_Jul78.pdf`.

**None of these has been read.** They are named here, not quoted: nothing in
this specification may cite them until a copy is in hand and ingested. What
they are wanted for: SH35-0069-3 for the control words and the SCRIPT/VS
language, SH35-0050-2 for GML and the Starter Set, SH20-9161-0 for what a user
is promised, and GH20-9175-1 to date the releases. Still not found: BookMaster
and BookManager BUILD, which are open question 2.

## 9. Open questions

Kept apart by kind, as framework.md section 8 asks.

### Requirement questions (his)

None are open.

**Answered, 27 December 2026.**

- *Fidelity* -- **"I don't see 100% visual fidelity as an absolute
  requirement"** (Shmuel). So the obligation is to the document, not to the
  page: a source that formatted on SCRIPT/VS formats here, its structure,
  sectioning, numbering, tables, references and emphasis intact, and its
  text in the same order with the same content. Identical line breaks, page
  breaks, hyphenation and justification are not promised, and no test asserts
  them. What a test may assert is that the same source yields the same
  structure, that nothing is dropped, and that output is stable from run to
  run, so a difference is a change in the program rather than noise.

  Where fidelity would cost correctness, correctness wins: a line broken
  differently is acceptable, text silently discarded to make a line fit is
  not. Where the original's behavior is genuinely wanted at the page level --
  a document whose pagination is part of its meaning, such as a manual with an
  index built by page -- that is handled as its own requirement when it comes
  up, not by promising the whole formatter is octet-exact. This also sets what
  the renderer interface of section 4 must carry: enough of the original's
  page model to place things sensibly, not enough to reproduce a 3800's
  output line for line.
- *ISCII is the ISO ASCII* (Shmuel) -- ISO 646 and its national variants, not
  the Indian script standard I had guessed at. So "no need for 7-bit ASCII or
  ISCII" means the processor need not support 7-bit character sets at all,
  neither US-ASCII nor the ISO national variants that replace `#`, `$`, `@`,
  `[`, `]`, `{`, `}`, `\` and `` ` `` with letters of another language. Input
  and output are 8-bit code pages and Unicode, as section 2 of framework.md
  says. The variants matter only as a reason not to write those positions into
  anything: a control word delimiter or a GML tag character must not be a octet
  whose meaning moves between 7-bit sets.
- *AFP printers are out of scope* (Shmuel, 29 December 2026), which settles
  it. **Advanced Function Presentation** is IBM's printing architecture, and
  SCRIPT/VS produced its page-printer output for the 3800 and 3820 through
  PSF; the four manuals on disk describe that path. Nothing here writes AFP:
  not as an output format, not as a renderer left possible for somebody
  later, and the AFP page printers are not among the logical devices shipped
  ([device-description.md](device-description.md) section 6). The output a
  user can read, print and send is PDF, which is also the thrust of section 1.

  What the AFP documentation is still good for is the *model*: it is where the
  original's page geometry, fonts and logical page structure were expressed,
  so it is worth reading for what a formatted page consists of. Reading it is
  not writing it, and no part of the design waits on it.

### Not a question but a need

- BookMaster and BookManager BUILD manuals, and documents to test with. The
   four DCF manuals of section 8 are now on disk; these are not.

### Design decisions (ours)

1. How the tag record of section 4 is carried: a stack per unit, or an index
   into one tree.
2. Which Markdown (section 5 asks the question; the answer follows from what
   the renderer can hold, not from scope).
3. *Answered* (Shmuel, 29 December 2026: "the workspace is the heart and soul
   of the design"): the two do not share a workspace, they share a line
   sequence, and the comparison framework.md section 4.2 asked for is
   [design.md](design.md) section 1.7.
