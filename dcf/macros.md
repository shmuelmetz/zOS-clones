# Macros

What a macro is in this implementation: how one is defined, what it is called
with, what is local to it, how it ends, and what happens when a macro has the
name of a control word.

Drafted by Claude (Opus 5) for the zOS-clones project, 30 December 2026, as the
first part of the program's step 1 ([document-processor.md](document-processor.md)
section 7: "DCF control words, symbols and macros, and the tag mechanism").
The component it specifies is `Definitions` ([design.md](design.md) section
1.2.2).

Grounded in two manuals, both read for this document on 30 December 2026:

- the *SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0, the level
  this project targets), `.DM [Define Macro]` at page 142 and `.ME [Macro
  Exit]` at page 245, from the extracted text in the manuals catalogue
  (`%LOCALAPPDATA%\manuals\z_OS_V3R2.text\`);
- the *DCF: SCRIPT/VS Text Programmer's Guide* SH35-0069-3 (Release 3, June
  1986), chapter 23, "Processing Macros", from the PDF in `Documents\DCF\`;
- the *DCF / Document Library Facility Messages* SH35-0048-09, messages 501,
  583, 584 and 585, from the catalogue's extracted text, after Shmuel pointed
  at the BookManager edition of it (whose CGI server now answers 404). This is
  the manual that says what the original SAYS when a rule is broken, and it
  settles several things this document had called differences.

Where this document says "the original", those are what it means, and which of
the two a statement comes from is named wherever they say different things.
The Language Reference defines the control words and the guide explains how
they are used, so the Reference governs where both speak.

## 1. What a macro is

"SCRIPT/VS allows you to define your own processing controls, called macro
instructions. A macro instruction can consist of SCRIPT/VS control words, GML
markup, symbols, text lines, and other macros."

A macro is therefore not a text substitution: it is a named sequence of input
lines, and running it means reading those lines as input. That is the whole of
why `Definitions` is a component beside `Symbols` and not a corner of it --
although the original keeps definitions in the symbol table, which is also why
a definition found in a library is "moved into the symbol table"
([script-command.md](script-command.md) section 2.4), and why both carry over
across a pass boundary.

A macro is called as a control word is: its name with a period in column one.
"Because SCRIPT/VS processes macros as control words, an undefined SCRIPT/VS
macro may be treated as an invalid control word."

**Macro substitution is a switch, and it is off until a document turns it on.**
"To process macros, you must explicitly specify .MS [Macro Substitution] ON in
your document before SCRIPT/VS encounters any of the macros. If SCRIPT/VS
encounters a macro when macro substitution is off, the first two characters of
the macro are treated as a control word." The Language Reference says what
becomes of such a call, and it is not what the guide says: "Macro calls are
treated as invalid control words if you have not enabled the .MS [Macro
Substitution] control word", and "If the macro name is the same as a control
word name and the .MS control word has not been enabled, the control word is
processed." The guide's "the first two characters of the macro are treated as
a control word" is the Release 3 account; the Reference is Release 4.0, and
this implementation follows the Reference: a call with the switch off is
reported as an invalid control word unless the name is a control word's, in
which case the control word runs. The message is the original's 501 E,
"INVALID CONTROL WORD OR MACRO ENCOUNTERED", whose own explanation already
names the cause as a possibility -- "A macro might be unrecognized if the .MS
[Macro Substitution] or .LY [Library] control words have not been used".

## 2. A name

"A macro name can be up to 10 nonblank characters long, without imbedded
blanks or special characters, and is not case sensitive. That is, the macro
name ABC is the same as the macro name abc."

Three things follow, and all three are kept:

- ten characters -- **kept, and the reason is not that the manual says so**
  (framework.md section 8, rule 16: a capacity limit is justified case by
  case). What depends on the number is the meaning of input that exists. The
  original resolves `.cecenter this line` as `.ce center this line`, with the
  blank inserted, *except* that "If you omit the first blank and the control
  word name and first parameter together form a valid macro name, the macro is
  processed rather than the control word, if macro substitution is on."
  Admitting an eleventh character enlarges the set of strings that are valid
  macro names, so a line a document already has could be read as a macro call
  where the original read a control word and its parameter. The limit is kept
  for that, not for tidiness, and design.md section 2.5 holds the case;
- **the names are uppercase.** The Reference says so while describing the
  library: "Because macro names are only in uppercase, names are folded to
  uppercase before the library is accessed." Folding is therefore not this
  implementation's convenience for a case-blind match; it is what the name is.
- **a macro name is case-blind where a document's symbol name is not.** The
  original says so of each in its own words, and this implementation does not
  tidy the difference away: a document written for the original may define
  `.PARA` and call `.para`, and may keep `&x` and `&X` apart, and both must go
  on working.
- "The name can be the same as the two-letter name of a control word, in which
  case its definition supersedes the function of the control word." That is
  not an accident to be guarded against; it is the mechanism documents use to
  revise a control word, and section 5 is about it.

## 3. The three forms of a definition

The original gives `.DM [Define Macro]` three forms, and a document in the
wild uses all three.

**One line, delimited.** `.dm para /.sk /.in 3 for 2 /&*` -- "The macro
definition elements (usually control words) are separated by delimiters. The
delimiter is the first nonblank character that follows the blank after the
macro name. It can be any character that does not appear in the line itself."
The line is broken at the delimiter into the macro's lines.

**Inline, `ON` to `OFF`.** Every input line between `.DM name ON` and `.DM OFF`
becomes a line of the macro. Three rules come with it:

- "The .DM OFF control word line must begin in column one of the input record
  and cannot contain the control word modifier."
- "Substitution and input translation will not be performed on these lines
  until the macro is invoked. ... This type of macro definition includes an
  implied .SU OFF and .SU ON and .GS TAG OFF and .GS TAG ON." So a symbol in
  an inline definition is saved as the symbol and resolved when the macro runs.
- "The inline form of the .DM control word requires that you completely define
  the macro each time", and "you cannot use an inline macro definition within
  another inline macro definition".

**Subscripted.** `.dm para(5) /.sk` -- "The macro line number in parentheses is
also called the subscript." A line may be defined on its own, in any order, and
"when the macro is used, it is executed in subscript order, which is not
necessarily the sequence in which the macro lines were entered". An empty
subscript, `.dm echo( )`, generates numbers "using an increment of 10": "If the
number is omitted from the parentheses, SCRIPT/VS uses an increment of 10,
starting at 10."

The subscript is what lets a document change one line of a macro "without
having to respecify the entire macro definition" -- `.dm para(10) /.in 5 for 1`
replaces that line, and `.dm para(12) /.kp 6` puts a new line between 10 and
15. Both are kept: a starter set is maintained that way.

**Two parameters the guide does not mention**, both from the Reference:

- `.DM name x`, a single alphanumeric character, "Indicates that you want the
  current value of a macro or macro line assigned to the symbol &x" -- and the
  trap that comes with it: "If you give two or more characters, SCRIPT/VS
  treats the first as a delimiter and the others as a line to be inserted in
  the macro definition." A document that means to read a macro back and
  mistypes the parameter silently defines a line instead, so this
  implementation reports a multi-character `x` as what the Reference says it
  becomes, rather than performing it in silence (section 6).
- `.DM name LIB` retrieves the macro's lines from a library: "the definition
  retrieved from the library completely replaces the current definition (if
  one exists). If LIB is specified but no definition with the macro name given
  exists in the library, the macro is undefined. ... The LIB parameter sets up
  an entirely new macro definition; no line number can be given with the macro
  name. The LIB parameter can be used independently of the setting of the .LY
  [Library] control word."

**`OFF` deletes, and with a subscript it deletes one line.** The Reference's
parameter list gives `OFF` one meaning across the three forms: it "Deletes a
macro definition or a line from a definition, or ends macro definition mode."
So `.DM name OFF` forgets the macro, `.DM name(n) OFF` forgets that one line,
and a bare `.DM OFF` on a line of its own ends an inline definition.

**The single-line and subscripted forms resolve symbols as they are read**,
which is why the original's own examples wrap them in `.SU OFF` and `.SU ON`:
"turn off symbol substitution ... before you define the macro, to allow the
symbol (rather than its value when the macro is defined) to be part of the
macro definition". The inline form needs no such wrapping, as above.

## 4. What a macro is called with

The original's answer is a set of local symbols, assigned afresh per call:
"Values are assigned to a new set of local symbols each time a macro is
called."

| Symbol | What it holds |
|---|---|
| `&*` | "the entire character string on the macro's input line (except for the macro name)" |
| `&*0` | "the number of tokens or words passed when the macro is called" |
| `&*1`, `&*2`, ... | the first token, the second, and so on |
| beyond the last token | null |

**What a token is, the Reference settles and the guide does not:** "blanks,
arithmetic operators, and parentheses delimit tokens. A single token can
contain these and other special characters if it is enclosed in single
quotation marks." So `.typeit Processing section 5...` gives three tokens, and
`&*0` is 3.

**The call's own symbols end with the call**: "Values for the symbols &*1
through &*n are established whenever a macro is invoked. These values are
local to the current level of macro invocation and are undefined at the end of
the macro."

A local symbol is any symbol whose name begins with an asterisk, not only
these: "Within macros, symbols can be defined with an asterisk (\*) as the
first character of the symbol name. Such symbols are local to the macro in
which they are defined." They nest properly -- "The symbol values are saved
when the macro calls another macro and are restored when the called macro
returns to the calling macro" -- and there is "another set for when no macro is
the current source".

**An undefined local symbol is null; an undefined global symbol is its own
text.** "All global symbols are considered text character strings if undefined
as symbols. All local symbols are considered null if not defined", and the
original's own note narrows the second: "Undefined local symbols are replaced
with null values only when the current input source is a macro."

**Fourteen is a limit with a reason, and it is the same reason.** `.IM` and
`.AP` set `&1` through `&14` and no more. Relaxing that looks harmless and is
not: "All global symbols are considered text character strings if undefined as
symbols", so `&15` in a document today formats as the characters `&15`, and a
fifteenth token would silently put a value where that text is. The number
stays, and design.md section 2.5 records why rather than leaving it to look
like inherited arithmetic.

**A null token is written `%`.** "When you want to assign a null value to a
macro symbol without also assigning null values to all subsequent tokens on
the input line, use the percent sign (%) to represent the null-value token."
So `.insert filea 10 % fileb 15` gives a null third token with the fourth and
fifth still in place. What `&*0` counts when a `%` is among them is still open
(section 7): the guide's example table is a scan this read could not resolve
column by column, and the Reference answers the question only for the *other*
token family -- `&1` through `&14`, which `.IM` and `.AP` set, where "the token
&0 is reset to the number of nonnull tokens". That is a different family and
is not evidence about `&*0`.

## 5. Ending, and a macro with a control word's name

"Ordinarily, processing of a macro ends after the last line of the macro has
been processed; control returns to the file or macro that invoked the macro."
`.ME [Macro Exit]` ends it sooner, and carries a feature worth stating plainly
because it is easy to implement wrongly: "If the remainder of an input line
containing a .ME [Macro Exit] control word is not null, it is saved until after
the macro is closed and then is processed as if it had been part of the calling
macro or file. This allows a macro to set its caller's local symbols." The
original builds a computed `GOTO` out of exactly that.

A macro with a control word's name is the part of the mechanism a starter set
is built on, and the original documents it as four moves:

- `.MS ON` makes a definition effective "whenever the control word is
  encountered"; with substitution off, `.EM [Execute Macro]` runs the macro
  regardless of the switch, and is also the only way to run a macro from a text
  line, since "Macros are not recognized in text lines".
- `.EC [Execute Control]` runs the control word "even though a macro of the
  same name might be defined", and so does the control word modifier (`.'sk`).
- A redefinition replaces, and does not extend: "The macro definition does not
  modify the control word function; it is used, as a macro, instead of the
  control word function. ... Be sure to define all the functions, implicit as
  well as explicit, that you want."
- A macro that calls its own control word by name calls itself. The original
  offers `.MS OFF` around the call and then says plainly when that is the wrong
  fix: for `.IM`, "when macro substitution is turned off, substitution is
  prevented for any macro that might be part of the imbedded file (as well as
  files it might imbed)", so the answer is `.EC`.

**Recursion is allowed and already bounded, and the bounds are the original's
own numbers.** The guide's advice above is how a document avoids a loop it
wrote; the Reference says what the program does when one happens anyway:
"Macros can be invoked recursively. To avoid looping situations for recursive
invocation, SCRIPT/VS keeps invocation counts for macros. If a given macro is
opened more than 99 times, an error message is issued and processing stops. If
more than 255 macros of any name are open at the same time, an error message is
issued and processing stops."

The messages manual carries both, as severity S -- processing stops:

- **583 S, "MACRO RECURSION LOOP."**: "A macro was encountered that, either
  directly or indirectly, called itself more than 99 times."
- **584 S, "MACRO NESTING LEVEL TOO DEEP."**: "The number of nested macro
  calls has exceeded 255."

**The two manuals do not say the same thing about the second limit, and this
document does not smooth it over.** The Reference says "If more than 255
macros of any name are open at the same time"; the messages manual says the
number of *nested* calls has exceeded 255. Those are different counts -- a
macro called 255 times in sequence, each returning, is not nested 255 deep --
and nothing on hand settles which the program does. This implementation counts
nesting depth, because that is what the message a user receives says, and
section 7 records the question.

Both limits are kept at those numbers, and both are settings rather than
constants in the program, because the Reference itself points a document that
needs more at the guide's "Tailoring SCRIPT/VS" chapter -- which is to say the
original's numbers are adjustable too, by rebuilding it. What this
implementation adds is in the message and not in the rule: both of the
original's messages print "an imbed trace ... if MESSAGE(TRACE) was
specified", which is the chain of files, not the chain of macro calls, and
only on request. Here the macro and the calls that reached it are named every
time, since "99 opens" without them tells a user nothing about which macro did
it.

## 6. Where this implementation differs

Each difference is where a user meets it, and each is a difference this
document owes a reason for.

**A macro's lines are characters, not octets** (design.md section 2.4: "macro
text is characters, so a macro may be written in any script"), so a macro may
be written in Hebrew and a token may be a Hebrew word. The original's macro
text is EBCDIC.

**A macro call with the switch off says that is what it was.** Not a
difference in what happens -- the Reference already makes it an invalid
control word (section 1) -- and a smaller one in the message than it first
appeared: 501 E's explanation already offers `.MS` and `.LY` as possible
causes. What this implementation adds is that it answers rather than offers.
It has the definition in hand, so it says that this name IS a defined macro
and that `.MS` is off, instead of listing what might be wrong.

**A multi-character `x` parameter is reported.** The Reference says it becomes
a delimiter and a line, which is a definition the document did not mean to
write (section 3). Here it is refused, naming what it would have defined.

**The order lines run in is reported, not only honored.** The original's own
text warns that execution order "is not necessarily the sequence in which the
macro lines were entered", which is a thing a user needs to see rather than
remember, so `trace=macro` prints a macro's lines in subscript order with the
subscript on each.

**A definition is refused with its reason, naming the macro**: a name over ten
characters, a name with a blank or a special character in it, an inline
definition inside another inline definition, a `.DM OFF` that is not in column
one or that carries the control word modifier, and an `x` parameter of more
than one character. The rules are the Reference's own. Where the original has
a message for the case, this implementation says what that message says and
more -- 501, 583 and 584 above; where it has none of its own, the text is this
implementation's, and `PSCnnnX` is the identifier (dcf_messages.ads), not the
original's bare number.

## 7. What is not settled here

Named so that nobody takes the silence for a ruling. The list is shorter than
it was when this document was drafted against the guide alone: the Reference
settled the recursion limits, what a token is, the `x` and `LIB` parameters,
and what `OFF` deletes.

1. What `&*0` counts when a `%` null token is among the tokens: every token,
   or the tokens that are not null. The Reference answers it for `&1` through
   `&14`, which is a different family (section 4), and the guide's own example
   table did not survive the scan.
2. Which characters a name may hold. The guide's "without imbedded blanks or
   special characters" is the whole of what either manual says about it; the
   Reference's token rule names the characters that delimit a *token*, which is
   not the same question. This document refuses a blank and nothing else.
3. Whether the `LIB` parameter's library and `.LY [Library]` are reached
   through the `Libraries` chains this project already has
   (script-command.md section 2.4). The Reference says only that `LIB` works
   "independently of the setting of the .LY [Library] control word", which
   settles that they are two mechanisms and not what either is here.
4. Settled since: `.GO [Goto]` and `... [Set Label]` are specified in
   [labels.md](labels.md), 30 December 2026. What matters to a macro is there:
   a macro's labels are its own, two labels of one name are allowed in a macro
   and the first is the one found, and the eight-character limit on a label is
   not inherited.
5. What `trace=macro` prints, beyond the subscript order of section 6. It wants
   the first real library to be worth reading the trace of.
6. Which count the second recursion limit is: nested calls, as message 584
   says, or "255 macros of any name ... open at the same time", as the
   Reference says (section 5). This implementation counts nesting, because
   that is what the message a user receives says it counted.
