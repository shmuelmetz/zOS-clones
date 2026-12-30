# Substitution: `.SU`, and the text variable `.DV`

When symbols are replaced by their values, how a document turns that off, and
what a `.DV` variable is once a value is characters and its font is not
written inside them.

Drafted by Claude (Opus 5) for the zOS-clones project, 30 December 2026. It is
the remainder of step 1's first family, "symbols and substitution (`.SE`,
`.SU`, `.DV`)" ([document-processor.md](document-processor.md) section 7):
`.SE`, the system symbols and the character references are specified in
document-processor.md sections 3.1 and 3.2 and built in `dcf/src/dcf_symbols.ads`;
the two control words that govern *when* and *as what* a value is inserted
had no document.

Grounded in one manual, read for this document on 30 December 2026: the
*SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0, the level this
project targets) -- `.DV [Define Variable]` at page 157 and
`.SU [Substitute Symbol]` at page 359 -- from the extracted text in the
manuals catalogue (`%LOCALAPPDATA%\manuals\z_OS_V3R2.text\`). Where this
document says "the original", that is what it means.

## 1. `.SU`: how long substitution lasts

```
.SU [n | ON | OFF | line]
```

Substitution is **ON** when a run begins. `.SU n` scans the next `n` input
lines and then stops; the default `n` is 1. `.SU ON` is open-ended, until a
`.SU OFF`. `.SU OFF` ends either -- an open-ended mode or an `n` not yet
exhausted. The line form substitutes that one line, and if it is written while
an `.SU n` is still running, that count ends too.

The count is of **input lines, control words as well as text**, not of
symbols.

The state belongs to the formatting environment ([design.md](design.md)
section 1.2.3), as the original puts it in the page environment, so `.SA` and
`.RE` carry it and a pass begins with substitution on.

### 1.1 What substitution does

**A line is substituted until nothing further can be.** A value that itself
holds a reference is resolved in turn, which is what the original calls a
complex symbol going through several stages.

**A name with no definition is left as it was written.** That is the global
rule; a *local* symbol inside a macro is null instead, which belongs to
[macros.md](macros.md) section 4 and is not restated here.

**A line that substitution reduces to nothing is a null line**, processed as
`.NL` does. A document can therefore write a line whose whole content is a
symbol, and get no blank line when the symbol is null.

**Substitution changes a line's length, and the two passes can differ.** The
original says plainly that a symbol defined on the first pass and substituted
on the second can format "slightly different in each pass" where the value and
the name are of different lengths. Nothing here removes that: it is what
multiple passes are. `Set_On` already answers which pass a value in force was
set on, and that is the diagnostic a document needs when it meets this.

### 1.2 Why a macro definition wants `.SU OFF`

The original's example is worth keeping because it is the one thing a document
author gets wrong: symbols inside a `.DM` definition are substituted **when
the macro is defined** unless substitution is off, so a counter macro
increments a number that was frozen at definition time. `.DM name ON` does not
need the `.SU OFF`, since the lines of that form are taken as written.

This implementation changes none of it. The rule is a consequence of when
substitution happens, not of how values are stored, so a document written
against it behaves the same here.

## 2. `.DV`: a variable that carries its own font

```
.DV symname [FONT fontname] [BASELINE b] [/string[/]]
.DV symname [TEXT] [/string[/]]
```

A defined variable is a symbol whose value is text to be set in a named font,
or shifted from the line's baseline, or neither -- `TEXT` being the plain
form. `FONT` and `TEXT` are mutually exclusive, as are `BASELINE` and `TEXT`;
where both of a pair are written the last one wins. The name is a symbol name
by the ordinary rules, and `.SE` and `.DV` share one namespace: the later
definition is the one that stands.

The string is introduced by **any delimiter character**, and the characters
within it are not examined. A closing delimiter is required where the string
has trailing blanks or ends with the delimiter character itself; the original
recommends one wherever the string ends in a symbol reference, and so does
this document. The string must come last on the line.

**What is in the string is text.** A character that would otherwise be a tag
delimiter, a control word separator or a reference is a character here, which
is what the original's GML profiles use `.DV` for: `.dv colon text /:` and
then `&colon.p` is the text `:p` and not a tag.

**Control words, tags and macro calls do not belong in the string.** The
original calls the result unpredictable; this implementation refuses them,
naming the variable and what was found, since "unpredictable" is not a
behavior a document can be written against.

## 3. Where this implementation differs

1. **A `.DV` value has the length of its characters.** The original's is
   longer than it looks: "the additional bytes in `&setdv` are required to
   indicate that the symbol was defined with the `.DV` control word", so a
   one-character defined variable answers 3 to `&L'`. That is the original's
   in-band marking showing through, and this design keeps markers out of the
   characters by rule -- a part of local state holds characters, internal
   metadata and external markers as three separate kinds (design.md section
   1.2.3). So the font and the baseline shift are metadata on the value, and
   `&L'&setdv` counts the characters a reader would count. **A document that
   relies on the original's inflated length gets a different answer here**,
   and it is hard to imagine one that does so on purpose; the difference is
   recorded rather than hidden.
2. **A defined variable may be compared.** The original says defined variables
   "should not be used in conditional processing with the `.IF`" -- advice
   that follows from those same hidden bytes. With the markers out of the
   characters, a comparison compares the characters, which is what a document
   writing `.if &arrow eq ...` means. The font and baseline take no part in a
   comparison; two variables of the same text in different fonts are equal,
   and [conditions.md](conditions.md) section 3 is where the comparison itself
   is specified.
3. **The hexadecimal cautions go.** `X'FE'` "is needed internally for symbol
   substitution", `X'40'` is always a blank and `X'16'` always a backspace:
   three statements about EBCDIC and about in-band markers, none of which has
   a referent here. A character is a character, and no code point is reserved
   to the processor.
4. **The special-character use largely has a better form now.** `.dv amp text
   /&` and its companions exist because the original had no way to write a
   character that the scanner would otherwise eat. `&$U'0026'` is that way
   (document-processor.md section 3.1), needs no definition line and cannot
   be redefined by accident. `.DV` is kept whole, because its other job --
   text in a named font, shifted from the baseline -- is not a character
   reference at all, and the GML profiles that use the old form must go on
   working.
5. **A string holding a control word, a tag or a macro call is refused**, as
   section 2 says, where the original formats something unpredictable.

## 4. What is not settled here

Named so that nobody takes the silence for a ruling.

1. What a `.DV` variable is to the model when it is substituted into running
   text. It carries a font and a baseline shift, so it is a styled run, and
   the three kinds of section 1.2.3 say where each part goes; what the *model*
   records of it -- whether a defined variable is a unit a renderer can see as
   one, or only characters with metadata -- waits on `Composition` being
   designed (design.md section 5 item 1).
2. Whether `FONT` may name a font list, as the original's remark 1 allows
   through `.DF ... LIST`. It depends on what a font name is here, which
   section 4.2's metrics service settles and `Open` does not yet.
3. What `.SU n` counts when a line it is counting imbeds a file. The original
   says "the next n input lines" and an imbed makes the next line arrive from
   somewhere else; whether the count follows the reader into the imbedded file
   or stays with the file that wrote the `.SU` is not stated, and no document
   this project has read turns on it.
