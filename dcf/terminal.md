# The document talks to the user: `.TY`, `.RV`, `.TE`, `.RD`, `.MG`

The five control words with which a document says something to whoever is
running it, asks a question, takes an answer, or raises a diagnostic of its
own.

Drafted by Claude (Opus 5) for the zOS-clones project, 30 December 2026.
`.RV` is the other half of symbols ([substitution.md](substitution.md), and
`.SE` in [design.md](design.md) section 1.3); `.TE` is an imbed, so it belongs
with [input-stack.md](input-stack.md); and `.MG` raises a message, whose
severity, identifier and destination are
[script-command.md](script-command.md) section 6. What had no document is the
family itself.

Grounded in one manual, read for this document on 30 December 2026: the
*SCRIPT/VS Language Reference* SH35-0070-07 (DCF Release 4.0, the level this
project targets) -- `.MG` at page 245, `.RD` at 308, `.RV` at 321, `.TE` at
393, `.TY` at 411 -- from the extracted text in the manuals catalogue
(`%LOCALAPPDATA%\manuals\z_OS_V3R2.text\`). Where this document says "the
original", that is what it means.

## 1. Saying something: `.TY`

```
.TY text
```

One line, to whoever is running the formatter, "no matter where the SCRIPT/VS
formatted output is going". It is not part of the document: not formatted, not
justified, not counted in the output. It **is** scanned for control word
separators, substituted for symbols, and translated by whatever `.TR`
translations are in force.

The original writes it to the terminal, or to the file-id `DSMTERMO`. Here it
writes the **`prompts` stream** (section 6), which is a terminal when there is
one and a file when the command says so.

`.TY` is the prompt: "You can use the .TY control word to issue a prompting
message before a .TE ... or .RV ... control word", since neither of those says
anything itself.

## 2. Asking for a value: `.RV`

```
.RV symname [=] [']
```

The `.SE` of design.md section 1.3, with the right-hand side read from the
user instead of written in the document: the line that comes back "is used as
the right-hand side of the equal sign", and anything `.SE` would accept there
is accepted here. The `='` form says to take the answer as a quoted string;
without it the formatter supplies the equal sign and the answer is evaluated
by `.SE`'s rules, so a value that needs a leading quotation mark must get one
from the control word or from the answer itself.

`.RV` with no operand is ignored and reads nothing -- the original's rule, and
this implementation keeps it: a document that writes a bare `.RV` has not
asked for anything, and blocking on a read would hang a run for nothing.

**No prompt is issued.** That is the original's behavior and it stays: the
prompt is the document's to write with `.TY`, and inventing one here would put
words of ours into a document's conversation.

## 3. Asking for lines: `.TE`

```
.TE [n | ON | OFF | line]
```

"The .TE control is, in effect, an imbed, where the 'file' imbedded is your
keyboard." `n` lines, 1 by default; `ON` until `.TE OFF`; and a `line` form
that processes the line it is given without reading anything, which exists
only because `.TE` is a type 1 control word.

So **`.TE` pushes the input stack** (input-stack.md section 1), and what it
pushes is the `input` stream. Three consequences the original states and this
keeps:

1. **`.GO` and a label line are refused inside it.** Branching needs a
   sequence that can be searched, and a stream being typed is not one
   ([labels.md](labels.md) section 6). The refusal names `.TE` as what is
   being read, not merely "a file".
2. **`.EF`, `.QQ` and `.QU` end it too**, because what it pushed is a file as
   far as the stack is concerned.
3. **Terminal input mode is part of the formatting environment**, so `.SA`
   saves it and `.RE` restores it, like any other part of that environment
   (design.md section 1.2.3).

## 4. Keying into typed output: `.RD`

```
.RD
```

The original stops a **2741 typewriter terminal** in the middle of the
formatted output so that the user can type something, which is not processed
in any way and "appears in the output exactly as it was typed"; it "is ignored
for non-2741 devices" and "is recognized only in the CMS environment".

The device is gone, the environment is gone, and this implementation never
types the formatted output at a typewriter. So `.RD` does here exactly what
the original itself does when the output is not being typed: nothing but the
continuation of the text lines before and after it. That is the original's own
rule for this case -- "If the output is not being typed at a terminal ... the
only effect of the .RD control word is to cause continuation of the text
surrounding it" -- which makes it faithful behavior rather than a stub, and it
costs a document nothing: a source carrying `.RD` formats, and formats the
same way, everywhere.

## 5. Raising a message: `.MG`

```
.MG /code/message/
```

The delimiter is any nonblank character that appears in neither the code nor
the message. The code is at most 16 characters and **its last character is the
severity**: `R` response required, `I` informational, `W` warning, `E` error,
`S` severe, `T` terminating; a null code is informational. A line with no data
at all is ignored.

| The original's letter | Here | What `continue=` does |
|---|---|---|
| `R` | informational, and nothing is read | nothing |
| `I` | informational | nothing |
| `W` | warning | nothing: the run goes on either way |
| `E` | error | `no` stops, `yes` goes on |
| `S` | severe | stops |
| `T` | terminal | stops |

Those are the four severities of script-command.md section 6 and no new ones:
a message the document raises is a message of the run, counted and reported
with the rest, and it moves the exit status exactly as a message of the
formatter's own would.

`R` deserves its own line, because the original is explicit: "If the code is
R, you must provide the terminal read using .RV or .TE for the response; .MG
does not do this for you." It stays that way. A control word that both asked a
question and read the answer would be a fifth thing in this family, and the
document already has two ways to read.

**What a `.MG` message looks like.** The original prefixes `+++` to mark a
message as the document's rather than the formatter's, and prints the code
only under `MESSAGE(ID)`. Here every message carries its identifier already
(script-command.md section 6), with the source and line it came from, so the
`+++` has nothing left to distinguish: a `.MG` message is reported like any
other, and what marks it as the document's is that its source is the document
and its identifier is the document's own. A document that wants the three plus
signs in its text can write them in the message.

## 6. Where the lines come from, and where they go

script-command.md section 2.3 has one set of named streams, reachable from the
command and from the document. This family uses two of them, and **naming the
second is a change this document makes**:

| Stream | Read or written by | From the command |
|---|---|---|
| `input` | `.RV`, `.TE`, `.RD` | `answers=` |
| `prompts` | `.TY` | `prompts=`, default the terminal, or standard error where there is none |

The original had both -- `DSMTERMI` and `DSMTERMO` -- and the design had only
the first. The cost of adding the second is three places, all changed in the
same commit as this document: the stream table and the option table in
script-command.md, and the `Working_Files` note in design.md that already said
"the terminal files", plural, without saying what wrote the outbound one.

**A read with no answers is a diagnostic, not a wait.** The original reads
`DSMTERMI` in batch; here, when the `input` stream is exhausted or there is
none, a `.RV` or `.TE` is an error naming the control word, the source and the
line, and the run stops or goes on by `continue=`. A formatter run from a
makefile must not hang waiting for a keyboard nobody is sitting at.

**An answer is read once, however many passes meet it.** The original
processes `.TE` "on each pass" under `TWOPASS` or `FPASSES`, which is coherent
when a person is sitting there and incoherent when the answers come from a
file: on pass two the stream has moved on, and the document would be answering
different questions with the same lines. So an answer read at a given control
word on the first pass is remembered and given again at that same control word
on later passes. A document therefore asks its questions once and formats from
the same answers on every pass, which is what the passes of script-command.md
section 3 are for.

## 7. What is not settled here

1. A document that *wants* different answers on different passes. It can
   branch on `&$PASS` (design.md section 1.3), so it can ask a different
   question; whether it may also get a different answer to the same question
   is open, and section 6's ruling says no until there is a reason.
2. Whether `prompts` and `messages` may be the same stream, and what becomes
   of the interleaving if they are. The original kept `DSMTERMO` and
   `DSMUTMSG` apart.
3. What `.TY` does with a `.TR` translation whose result is not a character of
   the prompt stream's code page. The translation is part of the formatting
   environment and the stream's code page is not, so the two can disagree, and
   [codepage](../codepage/README.md) has no substitution character to fall
   back on, by design.
4. `.QQ` and `.QU` are named here as enders of terminal input, on the
   original's authority, and are not themselves specified yet.
