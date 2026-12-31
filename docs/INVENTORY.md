# Inventory

This is the list of what the three projects simulate, what each piece does
here, and every way it differs from the original -- the record formats, the
space model, the member statistics, the diagnostics. Read an entry before
using the piece it describes: the differences are the part a user of the
original will not expect.

Framework section 6, rule 2 asks for an inventory before code, and section 8,
rule 5 makes an entry part of every change. This file is where the entries go,
and this page says what an entry is.

An inventory entry answers four things about one facility of the original:

| Field | What it holds |
|---|---|
| Facility | The command, service, control word or option, under the name the original gives it |
| Behavior | What the original does, in our own words, from the manual -- never from anyone's source |
| Interface | How it is called: operands, parameters, return codes, the conditions it raises |
| Source | The manual and the page, with the FORM code where IBM has one |
| Ours | `same`, `different` or `omitted`, and where a user meets the difference |

`different` and `omitted` are documented twice, as section 8.2 requires: in
the inventory, and where the user will meet it.

An entry is written before the code it describes, and is part of the same
change. An entry whose `Ours` column is empty is a facility nobody has built
yet, which is how this file doubles as the list of what is left.

## Format

One table per project, under a heading for the project, ordered as the
original's manual orders the facility -- not alphabetically, and not by the
order we happen to build things.

| Facility | Behavior | Interface | Source | Ours |
|---|---|---|---|---|

## DCF

### `DEVICE`: the logical output device

| Field | What it holds |
|---|---|
| Facility | `DEVICE`, the SCRIPT/VS option naming a logical output device |
| Behavior | The original names a device -- `TERM`, `1403`, `3820A`, `4250B4` -- and takes its formatting from a built-in table: lines per inch, page size, margins, line length, and for a page device the fonts. The tables come in families differing in rotation and paper size |
| Interface | Here a device is a file, not a table in the program: a `.dev` description of `name = value` lines, resolved through the `Devices` library chain, with `like` for the families. `Devices.Load` (dcf/src/devices.ads) returns its fields or raises `Device_Error`, whose message names every refusal; `Devices.Read` returns them without raising, and the `devcheck` command prints each field with the file it came from |
| Source | *SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0), "DEVICE: Specify a Logical Output Device" and the three tables following it |
| Ours | `different`. Three differences, each where the user meets it. **A device is data**: a new device is a new file and a site's own descriptions come before ours in the chain ([device-description.md](../dcf/device-description.md) section 3), where the original has a fixed table. **Nothing is defaulted**: a description states every field its class requires and a missing one is refused, where the original's table always has a value (section 4). **The default device follows the platform**: the original has one table and one default; here the command with no `device=` takes `text` on Linux, macOS and BSD and `text-crlf` on Windows, which is a choice between descriptions and never a field inside one (`Device_Default`, a body per operating system). **The fields are not the original's**: `nl`, `bs` and `carriage-control` say how a line ends and how a line is overprinted, which the original's tables leave to the printer, and the AFP page-printer families are out of scope, so none is shipped (section 6) |

### Font metrics: how wide a run of text is

| Field | What it holds |
|---|---|
| Facility | The width of text in a font, and how far the font reaches above and below the line: what `&$MAXA` and `&$MAXD` report, and what the formatter must know to decide whether a word fits |
| Behavior | The original takes a page device's fonts from its built-in table, keeps the current one in the active environment, and reports its maximum ascender and descender to the document as `&$MAXA` and `&$MAXD` (SH35-0070-07, Table 22). Line lengths on a line device are in characters; on a page device the formatter composes in the font's own measure |
| Interface | `Font_Metrics` (dcf/src/font_metrics.ads): `Open` reads the chain of the `fonts` library role, `Fixed_Pitch` says which kind a font is, `Advance` gives the width of a run at a size, `Ascent` and `Descent` answer `&$MAXA` and `&$MAXD`, `Cells` counts cells by the specification's rule, and `Cell_Width` converts a cell to a length where a fixed-pitch font says what one is wide. `fontcheck` reports what the chain holds |
| Source | *SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0), "DEVICE: Specify a Logical Output Device" and Table 22, "System Symbols for the Active Environment" |
| Ours | `different`. **A font's metrics are data in a library, not a table in the program**: one file per font in the `fonts` chain, so a shop's own font is a file and not a rebuild. **A font the chain has no metrics for is refused**, naming the font and each part of the chain, where the original has whatever its table holds; another font's numbers would lay out a document that cannot be printed. **`Advance` takes a run and not a character**, because a combining mark advances nothing, a cluster is one advance however many characters it holds, and a kerning pair is narrower than its two members. **A cell is a unit and not a count**: it becomes a length only through a fixed-pitch font, which is why a line device -- which has no font -- measures in cells and lines throughout ([design.md](../dcf/design.md) section 4.2, decided 30 December 2026) |

### `OPTIONS`: where a setting comes from

| Field | What it holds |
|---|---|
| Facility | The SCRIPT command's options, its `OPTIONS` option naming a file of more of them, and the pre-allocated ddnames that supply `LIB`, `SEARCH`, `SEGLIB`, `FONTLIB`, `PROFILE` and `FILE` without the command line |
| Behavior | Three channels: the command line, an options file whose options "are in addition to options you specify with the SCRIPT command and with other options files", so they nest, and the ddnames, bound before the program starts. Within a channel the last value given wins -- "no error results, although one option can cancel the effect of another". An option the command does not know is an error unless it begins with `@`, which keeps it and its suboptions for the document to read through `.GS` |
| Interface | `Dcf_Settings` (dcf/src/dcf_settings.ads): `Start` puts the documented defaults in place, `Take_Bound` reads `ZOSCLONES_PSCRIPT_<option>`, `Take_Options_File` reads a file and the files it names, and `Set_Word` takes a command-line word. `Provenance` answers in the words a diagnostic uses -- `device=1403, from ZOSCLONES_PSCRIPT_DEVICE`. The `pscript` command's `--show-settings` prints every setting with the channel that set it, and `--options` the defaults |
| Source | *SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0), "Command Options and TSO DDNAMES", "OPTIONS: Specify an Options File" and "@user-option" |
| Ours | `different`. **A fourth channel, and it is first**: the documented default, so that no option is unset and the defaults are testable. **The second channel is a variable, not a ddname**: `ZOSCLONES_PSCRIPT_<option>`, the mapping exact -- a caller binds a role before the run and the command line overrides it. **Every setting carries the channel that set it**, where the original's carries nothing: a run that behaves as nobody asked is usually a variable set in a profile two years ago, and the report names it. **A cycle of options files is refused**, naming every file in it; the original says nothing about one. **Three options cannot come from every channel** and are named rather than discovered: `options=` not from the file it names, `profile=` not from the profile, `syscmd` never from a document ([script-command.md](../dcf/script-command.md) section 4) |

### `MESSAGE`: what a message carries, and where it goes

| Field | What it holds |
|---|---|
| Facility | The `MESSAGE` option, its three parameters `ID`, `TRACE` and `DELAY`, and the severities that decide whether a run goes on |
| Behavior | The default is "a short message that includes the message text and the line number and text of the input last read when the error was detected". `ID` adds the message identifier, `TRACE` lists "the sequence of imbedded files, from the file that includes the next line after the error input line, backward to the primary input file", and `DELAY` accumulates messages in `DSMUTMSG` and appends them to the output. With `CONTINUE` processing goes on "unless a severe or terminal error is encountered" |
| Interface | `Dcf_Messages` (dcf/src/dcf_messages.ads): `Open` establishes the channel, `Report` takes one message with its severity, source, line, column, pass and imbed chain, `May_Continue` answers the severity-and-`continue=` question, and `Exit_Status` gives section 7's status. `Identifier` forms `PSCnnnX`, X being the severity's letter |
| Source | *SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0), "MESSAGE: Specify Message Options" and "CONTINUE"; *SCRIPT/VS User's Guide* SH20-9161-0, chapter 2 |
| Ours | `different`. **`ID` and `TRACE` are not parameters**: every message carries its identifier, and the imbed chain is printed whenever the failing source is not the primary input. The original's reason for making them optional is an 80-column 3270 line, which is not ours. **What was open is added**: the tag or macro open at that line, and the control word as the user wrote it rather than only what it expanded to. **A message is reported once however many passes meet it**, with the passes it occurred on; the original, formatting from the start on each pass, reports it per pass, which tells a user something happened twice when it happened once. **The counts are an interface**: a caller that is not a shell is given the counts by severity and never parses an exit status ([script-command.md](../dcf/script-command.md) sections 6 and 7) |

### Symbols: what a document sets, and the characters the processor supplies

| | |
|---|---|
| Facility | Symbols and substitution: `.SE [Set Symbol]`, the system symbols whose names begin with `$`, and symbol references in text |
| Behavior | "In symbol names, uppercase and lowercase letters are considered to be different; thus the symbols symbol1, Symbol1, and SYMBOL1 are three distinct symbols", while "Symbols whose names start with the dollar sign ($) are system symbols, and they exist only in an uppercase form" -- a lowercase reference to one of those is folded before resolution, and no other name is folded (macro names always are, and a symbol named by `.GS ATTVAL` or `OPTVAL` is unless `AS` gives the name). A symbol name holds at most 10 nonblank characters. The original supplies characters in that namespace already: `&$RB`, the required blank, and `&$FIGSP` |
| Interface | `Dcf_Symbols` (dcf/src/dcf_symbols.ads): `Start` puts the supplied characters in place, `Set` is what `.SE` does, `Set_System` is the only way a `$` name is set, `Value_Of` and `Length_Of` answer for a symbol, `Set_On` says which pass the value in force was set on, and `Character_Of_Code_Point` resolves `&$U'05D0'`. Values are `Wide_Wide_String` throughout |
| Source | *SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0), ".SE [Set Symbol]" and the system symbols; *DCF / Document Library Facility Messages* SH35-0048-09, message 585; [document-processor.md](../dcf/document-processor.md) sections 3.1 and 3.2; [design.md](../dcf/design.md) sections 1.2.2, 1.2.4, 1.3 and 2.4 |
| Ours | `different`. **A character may be written by code point or by Unicode name**, `&$U'05D0'` and `&$N'HEBREW LETTER ALEF'`, which the original has no form for at all: it is the one mechanism that substitutes text where text is being set, so it is the one to extend (document-processor.md section 3.1). The code-point form is built; the name form is specified and refused with the reason, since the lookup is ICU4C's (framework.md section 3.1) and nothing binds it yet -- the refusal names what is missing rather than reporting that the form is not a symbol. **Nine more characters are supplied** beside the original's two, each named once: `&$WJ`, `&$ZWJ`, `&$ZWNJ`, `&$SHY`, `&$NBHY`, `&$RLM`, `&$LRM`, `&$NDASH`, `&$MDASH`. No `&$NBSP`, because `&$RB` is already that character. **A value is characters and the length operator counts characters**, so a two-character Hebrew value has length 2 and not the 4 octets UTF-8 makes of it, and a character of plane 1 is one character (design.md section 2.4). **A document's own namespace is case-sensitive** where the `$` namespace is not: the specification folds system symbols and says nothing about the document's, and folding that one would merge two symbols a document had kept apart. **A `$` name a document tries to set is refused** rather than taken, which is the namespace doing the job it exists for. **The 256-character value limit is not inherited** (decided 30 December 2026, under framework.md section 8 rule 16: a capacity limit is retained only where a case is made for it, and every one of DCF's is set out in [design.md](../dcf/design.md) section 2.5). The original refuses a longer value (585 E, "SYMBOL VALUE LONGER THAN 256 CHARACTERS"), and the Reference says what the number is: "The maximum number of characters in an input line is 256 after all symbols have been resolved." It is the input line's limit, and the input line's is the record format -- the same class as the 80-column 3270 line behind the original's `ID` parameter, which this project already declines to inherit. A line here is read through the record I/O service, whose length comes from the source, so there is no 256 to enforce; and the original's 256 are octets of EBCDIC, not characters |

### Substitution: when a value is inserted, and the text variable

| | |
|---|---|
| Facility | `.SU [Substitute Symbol]` with `n`, `ON`, `OFF` and the line form, and `.DV [Define Variable]` with `FONT`, `BASELINE` and `TEXT` |
| Behavior | Substitution is ON initially; `.SU n` scans "the next n input lines, control words as well as text", default 1, and `.SU OFF` ends either an open-ended mode or an unexhausted count. "Each complex symbol can go through several stages of substitution until no further substitution can be done", and "any symbol name for which no definition exists is left in the input line as text". A line reduced to zero length "is processed by the .NL [Null Lines] control word". Substitution state "is included in the page environment". A macro defined while substitution is on has its symbols resolved at definition time, which `.DM name ON` avoids. `.DV` defines text in a named font or at a baseline shift, introduced by any delimiter, the string examined for nothing and written last; `FONT`/`TEXT` and `BASELINE`/`TEXT` are mutually exclusive, last one wins; `.SE` and `.DV` share a namespace and "the last definition given is used"; a string holding control words, tags or macros gives "unpredictable results"; and a `.DV` value carries hidden bytes, so a one-character variable answers 3 to `&L'` |
| Interface | Not built yet, beyond the symbol table itself (`Dcf_Symbols`). Specified in [substitution.md](../dcf/substitution.md); the substitution state lives in the formatting environment ([design.md](../dcf/design.md) section 1.2.3) |
| Source | *SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0), `.DV` page 157 and `.SU` page 359, read 30 December 2026; [substitution.md](../dcf/substitution.md) |
| Ours | `different`. **A `.DV` value has the length of its characters**, where the original's carries marking bytes inside the value and reports 3 for one character: this design keeps characters, internal metadata and external markers apart by rule, so the font and the baseline shift are metadata on the value and `&L'` counts what a reader counts. A document relying on the inflated length gets a different answer, which is recorded rather than hidden. **A defined variable may be compared**, since the original's advice against using one with `.IF` follows from those same hidden bytes; the font and baseline take no part, so two variables of one text in different fonts are equal. **The hexadecimal cautions go**: `X'FE'` reserved to substitution, `X'40'` always blank and `X'16'` always backspace are statements about EBCDIC and in-band markers, and no code point is reserved to the processor here. **A `.DV` string holding a control word, a tag or a macro call is refused**, naming the variable and what was found, where the original formats something it calls unpredictable. **The special-character use has a better form**, `&$U'0026'` rather than `.dv amp text /&`, but `.DV` is kept whole: its other job, text in a named font, is not a character reference, and the GML profiles that use the old form must go on working |

### Macros: a named sequence of input lines

| | |
|---|---|
| Facility | `.DM [Define Macro]` in its three forms, the macro name, the subscript that numbers a macro's lines, and `.MS [Macro Substitution]` |
| Behavior | "A macro instruction can consist of SCRIPT/VS control words, GML markup, symbols, text lines, and other macros." A name is "up to 10 nonblank characters long, without imbedded blanks or special characters, and is not case sensitive", and "macro names are only in uppercase". A line may carry a subscript, and "when the macro is used, it is executed in subscript order, which is not necessarily the sequence in which the macro lines were entered"; an omitted subscript generates one "using an increment of 10, starting at 10". `OFF` "Deletes a macro definition or a line from a definition, or ends macro definition mode". A macro's name may be a control word's, which "effectively redefines the control word". Recursion is allowed and bounded: "If a given macro is opened more than 99 times, an error message is issued and processing stops. If more than 255 macros of any name are open at the same time, an error message is issued and processing stops" |
| Interface | `Dcf_Definitions` (dcf/src/dcf_definitions.ads): `Define_Line` takes a document's own subscript, `Add_Line` a generated one, `Clear` empties a macro for the inline form's complete redefinition, `Delete` and `Delete_Line` are what `OFF` does with a name and with a subscript, `Line` and `Subscript_Of` answer in subscript order, and `Folded` gives the name as it is matched. Lines are `Wide_Wide_String` and are held as written |
| Source | *SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0), `.DM [Define Macro]` page 142 and `.ME [Macro Exit]` page 245, and *DCF: SCRIPT/VS Text Programmer's Guide* SH35-0069-3 (Release 3, June 1986) chapter 23, both read 30 December 2026; [macros.md](../dcf/macros.md); [design.md](../dcf/design.md) sections 1.2.2 and 2.4 |
| Ours | `different`. **A macro's lines are characters**, so a macro may be written in any script and a token may be a Hebrew word, where the original's macro text is EBCDIC. **The recursion limits are the original's own numbers** -- 99 opens of one macro, 255 open at once -- and what is added is the message: it names the macro and the chain of calls that reached the limit, where "99 opens" alone tells a user nothing about which macro did it. Both are settings, since the Reference points a document that needs more at rebuilding the original. **A call with `.MS` off says the name is a macro this run has a definition for**; the Reference already makes such a call an invalid control word, so what differs is the diagnostic and not the behavior. **A multi-character `x` parameter is refused**, naming the line it would otherwise have defined: the Reference says the first character becomes a delimiter and the rest a macro line, which is a definition the document did not mean to write. **The order lines run in is printed by `trace=macro`**, since the guide's own text warns that it "is not necessarily the sequence in which the macro lines were entered". **A generated subscript lands past the highest line the macro holds**, so it never replaces one; "starting at 10" is the empty macro's case of that rule, and neither manual says what the rule is for a macro that already has lines. **A name is refused for a blank and nothing else**: what counts as a "special character" is stated in neither manual, and refusing more would be inventing a rule ([macros.md](../dcf/macros.md) section 7). **The ten-character name limit is kept, and the case is the macro call's ambiguity**, not the manual's say-so: the original reads `.cecenter this line` as `.ce center this line` unless those characters "form a valid macro name", so an eleventh character would let a line a document already has be read as a macro call (design.md section 2.5) |

### Labels and branching: a position in a file or a macro

| | |
|---|---|
| Facility | `... [Set Label]` and `.GO [Goto]`, with the alternative forms `.GOTO` and `.GO TO` |
| Behavior | A label "marks a line in a SCRIPT/VS file or macro so that the line can be referred to in a .GO [Goto] control word". It "can be up to 8 characters long", must be "the first control word on the input line, beginning in column one", and needs no space after the control word. What follows it is an input line of its own: the first nonblank character after the label "is treated as if it were the beginning of a new input line". Scope is the unit: "SCRIPT/VS can only branch to a label within the same input file or macro. When a new file is imbedded or appended, a new set of labels is in effect". A file's labels must be unique and a duplicate is an error; in a macro duplicates are allowed and the search "finds only the first occurrence". `TO` is "ignored if present". An undefined label is an error and "processing terminates". The branched-from and branched-to lines "are processed as though they were two sequential lines from the SCRIPT file" |
| Interface | Not built yet. Specified in [labels.md](../dcf/labels.md); a macro's labels belong to `Definitions` ([design.md](../dcf/design.md) section 1.2.2) and a file's to the input stack in the local state (section 1.2.3) |
| Source | *SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0), `... [Set Label]` page 60 and `.GO [Goto]` page 179, read 30 December 2026; [labels.md](../dcf/labels.md); [macros.md](../dcf/macros.md) section 7, which deferred them |
| Ours | `different`. **The eight-character label limit is not inherited** (framework.md section 8 rule 16): a label ends at a blank wherever it is written, so a longer one cannot change the meaning of a line that already exists -- the test the macro name's ten characters passed and this one fails (design.md section 2.5). **A label is characters**, so it may be written in any script, where the original's are EBCDIC. **A label is found by index, not by search**: a macro's are known when it is defined and a file's are kept as it is read, so the Reference's performance advice -- branch forward only to a near label, branch back only near the top of the file, move loops into macros -- is advice a document does not need here. Behavior is unchanged, the first-occurrence rule for a macro's duplicate labels included, because a macro that has two was written against the original's answer. **The message for an undefined label names the label, the file or macro, and the line**; the original's says only that it was not found |

### Conditions: comparing, combining and the conditional section

| | |
|---|---|
| Facility | `.IF [If]`, `.AN [And]`, `.OR [Or]`, `.TH [Then]`, `.EL [Else]` with the long forms `.THEN` and `.ELSE`, and `.CS [Conditional Section]` |
| Behavior | Six tests -- `eq`, `ne`, `gt`, `lt`, `ge`, `le`, each with symbolic forms. The target is "any valid SCRIPT/VS input line containing a control word, a macro, or text", processed with "the first nonblank character after the second comparand treated as the first position of the subject line". `.AN` and `.OR` combine their test with "the most recently performed .IF [If], .AN [And], or .OR [Or]"; `.TH` runs its target when that was true and `.EL` when it was false, and "multiple .TH ... and .EL ... control words can follow". With no comparison performed, `.TH` processes its target and `.EL` does not. Nothing in the family breaks: "the .IF control word itself does not cause a break; the target control word might". Comparands reach 255 characters and "the shorter comparand is extended to the length of the longer with trailing blanks"; symbols in them "are resolved before the comparison is made" even with substitution off; a comparand holding a blank must be put in a symbol. `SYSPAGE` tests `EVEN`/`ODD` and `SYSOUT` tests `PRINT`, `TERM`, `PAGE` or `PS`, both uppercase only. `.CS n` takes `ON`, `OFF`, `INCLUDE` or `IGNORE` with `n` from 1 to 9, every code `INCLUDE` by default, the definitions part of the active environment |
| Interface | Not built yet. Specified in [conditions.md](../dcf/conditions.md); the stored result and the section codes live in the formatting environment ([design.md](../dcf/design.md) section 1.2.3), so `.SA` and `.RE` carry them |
| Source | *SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0), `.AN` page 66, `.CS` page 105, `.EL` page 164, `.IF` page 203, `.OR` page 274 and `.TH` page 395, read 30 December 2026; [conditions.md](../dcf/conditions.md) |
| Ours | `different`. **`gt` and `lt` order by code point, where the original ordered by EBCDIC**, and the case is in conditions.md section 3.1: a value here is characters, so an EBCDIC order would have to be invented for every character EBCDIC lacks -- every Hebrew letter in a document this project exists for -- and a locale's collation would make one document give different answers on different machines. Equality is unaffected; what changes is a comparison **across** classes, a letter against a digit or two letters of different case, which the Reference's own examples never make. **The 255-character comparand and the nine `.CS` codes are not inherited** (framework.md section 8 rule 16): no document can tell either was there except by exceeding it, and both were widths in the original's syntax (design.md section 2.5). **`SYSOUT`'s class comes from the device description**, not from a table of IBM model numbers, so a description says which of the four it answers to ([device-description.md](../dcf/device-description.md)). **`.AN` and `.OR` without a target are refused, naming the line**, where the original's syntax requires one and says nothing about its absence. **The long forms cost what the short ones do**, so the Reference's advice to prefer `.TH` and `.EL` "for performance reasons" is not repeated: it was advice about the original's scanner |

### The document talks to the user: `.TY`, `.RV`, `.TE`, `.RD`, `.MG`

| | |
|---|---|
| Facility | `.TY [Type on Terminal]`, `.RV [Read Variable]`, `.TE [Terminal Input]`, `.RD [Read Terminal]`, `.MG [Message]` |
| Behavior | `.TY` types one line "no matter where the SCRIPT/VS formatted output is going", to the terminal or to `DSMTERMO`; the line is not part of the document, is not formatted, and is scanned for separators, substituted and translated by `.TR`. `.RV symname` reads a line from the terminal and uses it "as the right-hand side of the equal sign" of a `.SE`, the `='` form taking it as a quoted string; with no operand it is ignored and reads nothing, and it issues no prompt of its own. `.TE` is "in effect, an imbed, where the 'file' imbedded is your keyboard", in the `n`, `ON`, `OFF` and line forms; `.GO` and a label line are not allowed during terminal input; `.EF`, `.QQ` and `.QU` also end it; terminal input mode "is included in the active environment"; and under `TWOPASS` or `FPASSES` a `.TE` is processed on each pass. `.RD` stops a 2741 typewriter so the user can type text that is not processed at all, "is ignored for non-2741 devices" and "is recognized only in the CMS environment"; with the output not typed at a terminal its only effect is the continuation of the surrounding text. `.MG /code/message/` delivers a message whose last code character is the severity -- `R`, `I`, `W`, `E`, `S`, `T` -- at most 16 characters, with `+++` prefixed and the code printed only under `MESSAGE(ID)`; `R` requires the document to do its own `.RV` or `.TE`; a line with no data is ignored |
| Interface | Not built yet. Specified in [terminal.md](../dcf/terminal.md); the streams are [script-command.md](../dcf/script-command.md) section 2.3, the severities its section 6, and `.TE`'s stack [input-stack.md](../dcf/input-stack.md) |
| Source | *SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0), `.MG` page 245, `.RD` 308, `.RV` 321, `.TE` 393, `.TY` 411, read 30 December 2026; [terminal.md](../dcf/terminal.md) |
| Ours | `different`. **A second named stream, `prompts`**, for what `.TY` writes: the design had `input` (`DSMTERMI`) and not the outbound `DSMTERMO`, so the stream table and the option table in script-command.md and the `Working_Files` note in design.md changed with this document. **A read with no answers is a diagnostic, not a wait**: a `.RV` or `.TE` with the `input` stream exhausted names the control word, the source and the line, because a run from a makefile must not hang on a keyboard nobody is at. **An answer is read once, however many passes meet it**, and is given again at the same control word on later passes, so a document asks once and formats from the same answers each pass. **`.RD` does what the original does when the output is not typed**: the continuation of the surrounding text and nothing else, the 2741 and CMS both being gone. **No `+++` and no `MESSAGE(ID)`**: every message already carries its identifier, source and line, so what marks a `.MG` message as the document's is that the document is its source. The 16-character code limit is dropped, the severity letter rule kept |

### `.WF`: writing lines during a pass, and imbedding them on the next

| | |
|---|---|
| Facility | `.WF [Write to File]` with `n`, `ON`, `OFF`, the line form, `TAG`, `IMBED` and `ERASE` |
| Behavior | Lines go to the file-id `DSMUTWTF`, or another the document binds with `.DD`. `.WF n` writes the next n lines, 1 by default; `ON` writes until `.WF OFF`, which "must be on a line by itself", with a blank before the parameter and no control word modifier; `TAG` writes "until the GML end tag that matches the start tag that activated the .WF TAG". While writing, "any .WF other than .WF OFF is ignored" and "`.WF` control words are not written to the file". Lines are written "without any processing other than input translation, symbol substitution, and tag processing", and lines imbedded later are substituted again "if any unresolved symbols remained after the first substitution". A block holding tags wants `.GS TAG OFF` before it unless the `TAG` form is used. `.WF` "cannot write into a file that is currently in use for .AP ... or .IM", a file ended by `.EF` without `CLOSE` included. Written data "is added after any existing data in the file" unless the file-id names a PDS member, where it replaces the member; in MVS `ERASE` and `IMBED` turn further on the allocation's `DISP` |
| Interface | Not built yet. Specified in [write-to-file.md](../dcf/write-to-file.md); the mechanism is the two sequences per working file in [design.md](../dcf/design.md) section 1.5, and the stream is `written` ([script-command.md](../dcf/script-command.md) section 2.3) |
| Source | *SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0), `.WF` page 428, read 30 December 2026; [write-to-file.md](../dcf/write-to-file.md) |
| Ours | `different`. **One rule for what a write does to what was there.** The original has three answers -- append to a sequential file, replace a PDS member, or whatever the `DISP` says in MVS -- and here the workspace holds a sequence per pass and the file is written once, from the sequence the last pass left, so no disposition can vary it. A document that relied on `DISP=MOD` was relying on JCL this implementation does not have. **Pointing a stream at an ordinary file is the command's decision**, `redirect=yes|no` defaulting to no, as `DDUT`/`NODDUT` were. **The written lines are characters**, through the record I/O service, so a document that writes Hebrew imbeds Hebrew. **The table of contents is not a second mechanism**: `DSMUTTOC` is the same two-sequence workspace as `DSMUTWTF`, differing only in which stream it names. The original's `DSMUTCTF` is STAIRS/VS CTF output, which `.SO` writes and this project does not implement |

### The input stack: imbed, append and end of file

| | |
|---|---|
| Facility | `.IM [Imbed]`, `.AP [Append]`, `.EF [End of File]` with its `CLOSE` operand, and the contrast with `.ME [Macro Exit]` |
| Behavior | `.IM` reads a file at once and returns to "the input line following the .IM control word". `.AP` is not a return: "the current file is closed, and the appended file is processed as a continuation", and what follows the `.AP` in the current file is not processed. `.EF` "simulates the end of the current file"; SCRIPT/VS "remembers the position of the .EF control word", so a later imbed "begins reading at the line following the .EF control word instead of at the beginning of the file, unless the CLOSE operand is used". Control words after a `.EF` on the same line are not processed. In a profile, what precedes the `.EF` is read before the primary input file and the remainder, the epifile, after it, "always started on a new page". In a macro, `.EF` "ends nested sources until it has ended the current file", where `.ME` "ends only the current macro". Files nest sixteen deep with no more than sixteen active, and a file left open by `.EF` "is left open, but it is not in the list of currently imbedded files". A file already active can be neither imbedded nor appended, and `.WF` cannot write one |
| Interface | Not built yet. Specified in [input-stack.md](../dcf/input-stack.md); the stack is `Input` in the local state ([design.md](../dcf/design.md) section 1.2.3) |
| Source | *SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0), `.AP` page 68, `.EF` page 163, `.IM` page 208 and `.ME` page 245, read 30 December 2026; [input-stack.md](../dcf/input-stack.md); [labels.md](../dcf/labels.md) section 6, which deferred `.EF CLOSE` |
| Ours | `different`. **The sixteen-level nesting limit is not inherited** (framework.md section 8 rule 16): no document means one thing at fifteen levels and another at seventeen, so what is kept is the bound's purpose, a settable depth with a far larger default as a runaway guard, and the count of files open at once goes with the table of control blocks it described. **The eight-character file-id is not inherited**, being the width of a field the original printed in messages and trace output; a message naming a file can be wider here. **A file's remembered position is local state**, so a pass begins with every file closed and no position carries between passes. **Tokens are characters**, as a macro's are. Behavior is otherwise unchanged, the epifile's new page included. **Why looping in an imbed file may want `.EF CLOSE`** is reasoned, not quoted: repetition requires it, since a file ended by a plain `.EF` resumes after that line and a second imbed reads nothing; the branching inside the file requires nothing (input-stack.md section 5) |

## ISPF

The inventory comes from the z/OS 3.2 ISPF manuals, as
[ispf.md](../ispf/ispf.md) says.

### The data model

The behavior column is written from the manuals named in the source column;
nothing here comes from anyone's source code. `Ours` reads `planned` where the
specification settles it but no code exists yet -- framework.md section 4.1,
"The data model".

| Facility | Behavior | Interface | Source | Ours |
|---|---|---|---|---|
| Partitioned data set | A directory of members in one data set; a member is addressed by name, and the directory holds an entry per member and per alias | Allocation attributes (RECFM, LRECL, BLKSIZE, directory blocks); members opened by name | *z/OS DFSMS Using Data Sets*, chapter on partitioned data sets | **different**, planned: a library is a directory and a member a file in it, so there is no 8-octet name limit and no compaction; the directory entry is kept as a file of its own |
| Member statistics (SPF statistics) | Version and modification level, creation and last-change date and time, current, initial and modified line counts, and userid, kept in the directory entry; optional, and absent for a member never edited under ISPF | ISPF library access services (LMMSTATS, LMMLIST), and the member list | *ISPF Services Guide*, LMMSTATS and LMMLIST | **same**, planned: the same fields, in our own directory entry; a member without them reports blanks, and statistics a PC editor cannot maintain are recorded as unknown rather than as zero |
| Member generations | A member may keep earlier generations, retrieved by a relative number | ISPF library access services; the generation operand on EDIT and member list commands | *ISPF Services Guide*; *ISPF User's Guide Volume II* | **same**, planned: numbered relative to the current generation, 0 for current and negative backwards, with the count a property of the library and reached only through the package, never by naming a file. The original's physical organization is not promised |
| Alias | A second name in the directory for an existing member | Directory entry; ISPF member list shows the alias | *z/OS DFSMS Using Data Sets* | **same**, planned: the entry names the member it is an alias of. Deleting the member deletes its aliases, and says which (Shmuel, 28 December 2026; [pds/FORMAT.md](../pds/FORMAT.md) 3.6). How the original treats them is still to be checked in the manual |
| Concatenation | Several libraries searched in order for a member | ISPF library access services (LMINIT with a list); DD concatenation | *ISPF Services Guide*, LMINIT | **different**, planned in part -- what a concatenation means when the parts carry different code pages is section 4.1, "Still to decide", item 3 |
| ENQ serialization | A member or data set is serialized across the system | ISPF does the ENQ; a conflict is reported to the user | *ISPF Services Guide* | **different**: no system-wide ENQ exists here, so the package locks, and a lock that cannot be taken is reported with the name of the library or member and what holds it |

## Wylbur

No entries yet. Two manuals describe different programs -- NIH Extended
WYLBUR and SuperWylbur -- so an entry names which one it is from, and where
they differ it says both.

## Execution services: the host command

**Difference from the original.** TSO's command processor ran TSO commands; the
command option here runs a command of the system the program is on -- a shell
command on Linux, macOS, BSD and ArcaOS, cmd or PowerShell on Windows -- and
captures its output into the Session Manager log. The TSO and TSOCMD commands
keep their names for compatibility; what the neutral name for the same service
is has not been decided.

Specified in `exec/REQUIREMENTS.md`, 30 December 2026. **The service owns
none of the three standard streams**: a command uses the stdin, stdout and
stderr its invoker gives it (Shmuel, 30 December 2026), so capture is a caller
handing over a destination -- ISPF's Session Manager log, or Rexx's `ADDRESS
... WITH` -- and where two streams interleave is the host's buffering and not
this service's to improve. The return code is the process's own exit status,
with a signal reported as a signal and not as a shell's 128 + N, which Windows
has no signals for anyway.

**No code yet**: the neutral name for the host environment is open and is
Shmuel's -- `TSO` and `TSOCMD` keep theirs for compatibility, and the word a
user types on a PC is also the Rexx host environment a macro addresses, so one
choice settles both.

Not job submission: a job sent to Hercules or spawned as a process is
framework.md section 4.3's first requirement, is off the critical path, and
nothing here serves it.

## Lines: the shared line sequence

**Difference from the original.** There is no such thing to differ from: a
line sequence is a structure, not a facility of z/OS. What it records is where
the structure sits, which framework.md section 4.2 and `dcf/design.md` section
1.7 settle: line operations belong to a workspace, not to the simulated PDS,
and the one part the editors' workspace and DCF's share is an ordered sequence
of lines with insert, delete, replace and append. So the shared package is
`Lines` and not `Workspace`.

Two things a caller should know:

1. **A position is physical, and it moves.** Inserting before line 3 makes the
   old line 3 into line 4, so a caller holding 3 across the insert names a
   different line. An identity that survives editing is a key, and a key is a
   numbering, which this package does not have -- `Sources.Line_Number` is the
   type for one, and sequence numbers are explicitly not part of what the two
   workspaces share (`dcf/design.md` section 1.7).
2. **A position that does not exist is refused, naming it and the count**, and
   a range with one end past the sequence deletes nothing at all rather than
   deleting the part that exists (framework.md section 8, rule 0e). Appending
   is its own operation, so nothing needs a clamp; `Insert` does take
   `Before => Count + 1`, which is the line `Append` puts there.

Only the sequence is built. Whether `Lines` is one package or two -- a
sequence and an editing history over it -- is `dcf/design.md` section 1.7's
open question, and the editors answer it: "DCF uses the sequence either way".
Nothing here forecloses a history, since every operation names a position and
carries its own text.

`lines/REQUIREMENTS.md` is the specification; `lines/tests/t_lines.adb` calls
the package (47 assertions). There is no command: a line sequence is not
something a user runs, and `make lines` builds the suite alone, as it does for
the diagnostics service.

## Record I/O: blocking, and what a record is

**Difference from the original.** A record here is what RECFM and LRECL
define, and nothing else. Three differences a user may meet:

1. **Blocking is not simulated, and BLKSIZE has no relevance.** F and FB give
   the same records, and so do V and VB: a block says how many records reach
   a device in one write, and a PC has no such device -- its unit is the
   sector, chosen by the file system. Nothing here takes a BLKSIZE as input.
   A member brought from a real data set may carry one as a datum about its
   origin, for writing back; it changes nothing that is read.
2. **Spanned records are refused, not read.** A record whose descriptor
   carries segment flags is reported by name. Reading one as unspanned would
   truncate it, and truncating data silently is worse than declining.
3. **An undefined octet stops a conversion.** Where the original's utilities
   would substitute, this service names the octet, its position and the page.
   A caller that wants the octets can have them: it asks for the record and
   does not ask for text.

Where a user meets each: a member with RECFM=VBS, a conversion of a member
holding octets its code page does not define, and any place BLKSIZE is
expected to change what is read.

### Space: the count is in clusters, the sector is the device's

A partitioned data set on the original is allocated in tracks and cylinders of
a device whose geometry the user states, and a block size says how many
records go into one physical write. On a PC neither applies: BLKSIZE has no
relevance, the device's unit of transfer is the sector (512 octets, or 4096 on
an Advanced Format drive), and the file system allocates in clusters of whole
sectors. A library is counted in **clusters** (Shmuel, 28 December 2026:
"Count in clusters"): the cluster is the file system's allocation unit, it is
what a file actually occupies, and it is the one unit every volume has, since
a volume with no device behind it allocates all the same. The device's sector
is read and reported beside it as information, and is "none" where there is
no device to ask. What a library states is its allocation, in clusters: a
simulated quota, and nobody's device property.

Six differences a user may meet:

1. **A member of a few octets costs a whole cluster.** On a volume with 4 KiB
   clusters, a seven-octet member occupies 4096 octets, as it does for any
   other file on that volume. The original charged by its own block size, so
   the same member cost a different amount there.
2. **The library cannot state its unit.** `sectorsize=` in a header, or as a
   field of `--set-library`, is refused with what the volume reports, rather
   than obeyed: a stated unit would charge members by arithmetic no device
   performs. Libraries written before 28 December 2026 carry the word and are
   refused until it is taken out; `allocated=` is unaffected.
3. **The unit is fixed when the library is created, and travels with it**
   (Shmuel, 28 December 2026: "The allocation unit is the cluster size when
   the library was created; it does not change if you copy it to another
   device"). The cluster of the volume it was made on is recorded in its
   header as `cluster=`, and copying the library to a FAT32 stick with 32
   KiB clusters leaves its members costing what they cost where it was made:
   the accounting is the library's, not the medium's. `--space` names the
   volume underfoot when that volume allocates otherwise, so a user can see
   both numbers. A library made before the unit was recorded takes the
   cluster of the volume it is on and records it the next time it is
   written.
4. **On a volume with no device, the space is still modelled; the sector is
   reported as none.** The sector reported is the device's -- the octets it
   reads and writes, which on an Advanced Format drive is not the sector the
   volume presents (Shmuel, 28 December 2026: "Report the device's sector").
   Some volumes have no device to ask: a tmpfs, a procfs or an overlay on
   POSIX, a network share or a driver that does not answer the alignment
   query on Windows. The presented figure is never substituted for it. Since
   nothing is charged in sectors, such a library is accounted for like any
   other, and only the `device-sector` line says "none".
5. **An entry file of level 1 states its allocation in sectors.** That number
   cannot be converted: the sector it was stated in was the one that volume
   presented at the time, which this package no longer asks for. Such a
   library reports its space as not modelled and names the figure, and
   `--set-library allocated=<clusters>` restates it. Writing the library
   again writes an entry file of level 3.
6. **A generation's number says when it was made, not where it sits.** The
   number in `ALPHA.G0007` rises with each generation made and is never
   reused, so the newest is the highest and nothing is renamed when a new one
   arrives: making a generation is one rename of the current copy and copies
   no content, and a recovery is two renames, the second undoing the first if
   it fails. An entry file of **level 2 or less** numbered them by position
   (`ALPHA.G01` was the newest, and every push shifted them all down): such a
   library is read as it stands and converted at the first write, oldest
   first, so an interrupted conversion carries on where it stopped. A
   recovered generation **becomes** the current copy rather than being copied
   into it, so the library never holds the same content twice -- a difference
   from the behaviour before 28 December 2026, in the user's favour.
7. **A concatenation resolves names and nothing else.** The first part
   holding a name wins, as on z/OS; a member's attributes, its code page and
   its statistics contract come from the part it was found in; a part may
   itself be a concatenation, and `[` `]` in `--concat`'s argument list build
   one. A name held by more than one part is **shadowed**: the copies behind
   the winner cannot be reached through the chain at all, so they are named
   (`also in part 2 pds`) rather than passed over. A cycle is refused when
   the part is added, however deep it lies. **A write goes to the first part**, whatever part a
   read of that name would find, which is what a DD opened for output and an
   ISPF edit do on the original; `--concat`'s `write-to` line says so, and
   `--concat-add` says before it writes what the new copy will hide. A delete
   takes the name out of the first part only and is refused -- naming the part
   that does hold one -- rather than reaching further down. Whether a part can
   take a write is the **format's** property: a PDS can, an archive class
   answers no until its writing is written, and the refusal says that is this
   program's limit and not the format's, since a zip allows adding and
   replacing members at the expense of space.
8. **A concatenation reports space part by part, in octets, and never a
   total** (Shmuel, 28 December 2026: "it's an allocation and chaining issue,
   not just quota"). The parts allocate separately, each on its own volume in
   a cluster of its own size, and a tar or a zip allocates nothing of its
   own, so octets are the only unit they share; each part's own unit is
   printed beside its figures.

Met in `pdsutil --space`, in `--add` and `--replace` when they run out of
room, and in the refusals above.

### Creating, copying and listing a library

The original's utilities allocate a data set, copy one data set into another
(IEBCOPY), and list what is in it (ISPF 3.1, or a member list). Ours are four
commands of `pdsutil`, asked for on 28 December 2026 ("1. create pds / 2. copy
pds, linearizing runs of clusters / 3. copy from one archive format to another
/ 4. list"):

| Command | What it does |
|---|---|
| `--create <library> [field=value ...]` | makes the directory and the entry file, and states what the library carries: `lrecl`, `maxgens`, `allocated`, `dirblocks`, `reuse`. Nothing is allocated until a member is added, and creating over a path that exists is refused |
| `--copy <from> <to>` | copies every member in the source's order. Each member is written once, in one run, so the copy starts with no waste whatever the source had -- the linearization. Into a library this command creates, the source's definition travels with it (lrecl, maxgens, reuse, dirblocks) and its allocation is restated in the cluster size of the volume the copy lands on. **A library that was already there keeps everything of its own** -- definition and space alike -- and the copy merges into it, as the original's own utility does, saying what it added and what it replaced |
| `--copy` between kinds | the same command: the source is read through the abstract class, so a tar comes in exactly as a library does, and what the source's format could not keep is reported ("none in the source to carry") rather than invented |
| `--list <library>` | the library's own fields, then one line a member: version and modification, when it was last changed, the current line count and who changed it, or `no-stats` where the format keeps none |

Differences from the original: a copy is between libraries this program can
open, which is any format it reads and, so far, only the directory form to
write; the original's IEBCOPY also selects, excludes and renames members, which
is not here yet. What a copy costs in statistics is reported before it is paid,
which the original leaves to the user to know.

A command that fails changes nothing, and no library is copied to arrange it.
`--copy` into a library that is not there yet is built in a staging library
beside the target (`<target>.staging`) and renamed into place at the end, which
costs nothing because there is no library to copy. `--copy` into a library that
is already there writes into it directly and finds the room for every member
before writing the first, so a copy that will not fit fails while nothing has
been written; each member then lands whole or not at all, and the report says
which ones landed. `--recover` needs neither, because a recovery is two renames
that undo themselves. A directory the command created goes with the failure, and
a diagnostic names the library the user named. The original does not promise this
-- an IEBCOPY that abends partway leaves what it had copied -- so this is a
difference, and it is in the user's favour.

A line's own modification level, the two columns beside the number in a statistics-bearing standard field, is read and kept rather than dropped: `Sources.Modification_Level_Of`, with `No_Level` for a line that records none, since 00 is a level and cannot stand for the absence of one. `pdsutil --lines <stream> --seq=73:78:80` lists it beside the number. A number is listed in the form its own numbering uses -- whole digits for ISPF and IEBUPDTE, `x.y` for WYLBUR, whose numbers are fractional -- which the number itself says: `Sources.Line_Number` is a union of three states (absent, whole, fractional), made with `Whole` or `Fraction` and shown by `Image`. The source is asked only for the width a listing pads a line with no number to (`Number_Width`, `Shown`).

Met by `tests/pds/t-commands.rex`, which runs the command. What the packages do is met by the Ada suites in `pds/tests` -- the library and its entry file, numbering, space, generations, the kinds of source, concatenation and what a format can keep -- each calling the package it tests rather than reading `pdsutil`'s report (framework.md section 8, rule 13). The ooRexx suites that remain are the command's own interface: the options it takes, the fields its reports name, the refusals it prints, and two whose subject IS a process boundary -- the WYLBUR decoder held against the tools repository's ooRexx encoder (`t-kinds.rex`), and a stream read from a pipe (`t-streams.rex`).

### What each archive format can keep of a member

The original keeps the ISPF statistics in a directory entry's user data, so
every format that carries a directory entry carries them and every format that
does not, does not. This project reads several formats, and says which is which
before anything is written (Shmuel, 28 December 2026: "some, e.g., iebcopy, can
carry ispf statistics, but others, e.g., directory, 7z, cannot. for those
formats with A support, define mappings").

Ours: the abstract class (`pds/src/libraries.ads`) asks three questions of
every format -- whether it keeps statistics at all (None, Native,
By_Extension, Inherited), how faithfully field by field (Absent, Kept,
Narrowed, Derived), and where in the format each statistic goes. `pdsutil
--format <library>` prints all three. The mappings are defined in
[pds/FORMATS.md](../pds/FORMATS.md): one keyword vocabulary for the formats
that have room for a vendor's own data (tar's pax header, a zip entry
comment), the user data layout for this project's own library format, and the
original's own layout, read as it stands, for an IEBCOPY unload.

Met today by a directory whose files are the members, which keeps every
statistic in its entry file,
and by tar, which keeps none and says so. The other formats are drafted and not
built (`pds/src/draft/`): the byte-stream library, IEBCOPY, XMIT, AWS tape,
zip, 7z, TERSE, and the compressed wrappers. Two of those carry a library
because they were built to: an IEBCOPY unload, and a TERSE of a partitioned
data set, which packs the directory with the members (*z/OS MVS Diagnosis:
Tools and Service Aids*, "AMATERSE: Pack and unpack a data set"). A wrapper --
a tape image, a compressed stream -- answers for what it found inside rather
than for what its own format allows.

### The directory is indexed, not searched from one end

The original has two forms, and this project follows the later one in its
directory. The PDS keeps a directory that is searched linearly; the PDSE
replaced it, because a directory searched from one end does not survive the
number of members people keep in a library (Shmuel, 28 December 2026: "there
was a parallel evolution in mvs, when pdse replaced pds and its linear
directory").

Ours, as specified in [pds/FORMAT.md](../pds/FORMAT.md) section 3: entries in
name order within a cluster, clusters that split when they overflow and merge
when they empty, taking clusters from and returning them to the library's own
free list, with an index of separating names above them. A lookup reads a
cluster per level, a listing is a walk of the entry clusters in order, and
adding a member writes one cluster rather than the whole directory.

Met wherever a library is opened, searched or listed. Not built yet: what is
in the code keeps each member as a file of the file system
([pds/REQUIREMENTS.md](../pds/REQUIREMENTS.md)).

### Member lists are in code point order

The original lists members in EBCDIC order: letters before digits. Ours lists
them in the order of their Unicode code points, without regard to case
(Shmuel, 28 December 2026: "Code point order"), so digits come before letters:
`A1` is listed before `AB`, where z/OS lists `AB` first. A member name here may
use any script, and EBCDIC gives most of them no order at all.

Met in every member list, and by any program that expects one in EBCDIC
order. Specified in [pds/FORMAT.md](../pds/FORMAT.md) section 3.1; not built
yet.

### Diagnostics: the whole text of a message

An Ada exception message holds 200 characters on this compiler and drops the
rest without a word. Diagnostics here carry identifying details -- the value,
the column, the count, the list of what is accepted -- and those sit at the
end of the sentence, so truncation removed exactly what
`docs\PERSONAL-RULES.md` requires a message to carry. Every diagnostic in the
repository is raised through `Diagnostics.Fail`, which keeps the whole text
and fills the exception message with as much of it as fits; a handler calls
`Diagnostics.Text_Of` and prints all of it. A caller that knows nothing of the
package still gets the beginning from `Exception_Message`.

Reading does not consume: one occurrence may be read as often as a handler
needs to, since a handler that prints a diagnostic and then looks in it for
what to do next is an ordinary handler. `Text_Of` cleared what it returned
until 30 December 2026, and a second read of one occurrence then answered with
the truncated exception message instead of the whole text. What keeps one
occurrence's text from reaching another is the comparison inside `Text_Of`,
which asks whether the occurrence's message is, in full, the message the last
`Fail` put there; at most one diagnostic is held in any case, because `Fail`
replaces it.

The 200 are octets, not letters. Member names may hold any Unicode letter or
digit, so a diagnostic can be Hebrew, Greek, Cyrillic or Han, and a cut at
octet 200 can fall inside a letter. `Fail` cuts between characters instead:
it steps back to the leading octet of the character the limit fell in, keeps
that character if it ends at or before the limit and gives it back entire if
it does not. A message therefore loses at most three octets to the boundary,
and the whole text keeps them. The reason is not tidiness: octets that are
not UTF-8 make a console print a replacement character, can make a log
pipeline reject the line and lose the diagnostic altogether, and raise
`Ada.Strings.UTF_Encoding.Encoding_Error` in a handler that decodes the
message to display it -- a second fault, in place of a diagnostic, while the
first is being reported.

Met wherever a message runs long: the header refusal that names the volume's
units is 316 characters, and arrives whole.
`diagnostics/tests/t_diagnostics.adb` (`make diagnostics`) checks it for
ASCII, two-octet and three-octet text by raising each through `Fail` and
asking the service what a handler sees. It replaced `dgtext`, a command that
existed only so that a test could read four numbers back from it, and the
suite is better for it: the text is now a string in the program that raises it
rather than an argument built inside the command, because a command line does
not carry UTF-8 intact (framework.md section 8, rule 13).
