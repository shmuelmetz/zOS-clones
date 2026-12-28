# Wylbur for the PC

Draft by Claude (Opus 5.5), 13 December 2026; the notes on NIH's syntax
revised by Claude (Opus 5.6), 23 December 2026. A separate project: the only things
it shares with ISPF and DCF are the decisions in [framework.md](../framework.md).

**Decided:** at least SuperWylbur. It is the minimum, not the limit.

**Decided:** compatible means complete. A subset is not compatible. This applies
to both SuperWylbur and NIH Extended WYLBUR, including their procedure languages.

Not yet a proposal, but the manuals needed to write one are now at hand.

| Version | Use here |
|---|---|
| SuperWylbur | The minimum set of functions. Clean room only |
| NIH Extended WYLBUR (1980) | Public domain. Used for its functions. NIH's own successor to the original; eight manuals of December 1980 are at hand |
| Original NIH WYLBUR (1978) | From Stanford's, extended by NIH; the February 1978 manual is on Bitsavers |
| Stanford (1968) and Argonne (1977) | Manuals on line, for reference |
| OBS WYLBUR | Not relevant |

SuperWylbur's owners, according to Shmuel Metz: Optimum Systems Inc (OSI), then
EDS, then SuperWylbur Systems Inc (SSI).

**SuperWylbur manuals.** Five HTML manuals from SSI, Version 4.3, September 1996,
last revised 21 April 1997:

| File | Manual | Contents |
|---|---|---|
| CMDGUIDE | Command Guide | About 120 commands, as reference |
| TEXTEDIT | Text Editing | Line and full-screen editing, ranges, patterns, data sets, messages |
| MACRO | Macro Programming and User Panels | Macro language, about 160 functions, user panels |
| DOCPREP | Document Preparation | ALIGN, JUSTIFY, marker commands, PAGINATE, contents and index |
| JOBENTRY | Job Entry and Retrieval | Submission, status, FETCH, job control |

Each may be copied in reasonable numbers if it is complete, keeps its notice and
costs no more than a nominal charge. So volunteers can have whole copies, but our
own manual must not reuse the text. The README calls the HTML versions a work in
progress.

The specification starts from the NIH functions, then adds what these manuals
have beyond them.

**What the manuals show** (from a first look, not a full reading):

- *Ranges* select lines by number, by content, by ordinal (`1ST AFTER 'DATE'`,
  `EVERY 2ND START 1ST OF ALL`, `BETWEEN`), by column, and relative to other
  lines. COMPLEMENT, INTERSECTION and UNION combine sets of lines. Searches
  nest: START and BETWEEN each take a search of their own. The full syntax is
  in the [comparison chart](https://github.com/shmuelmetz/tools/blob/main/Wylbur-NIH-SuperWylbur/README.md#superwylburs-associative-ranges-in-full).
- *Patterns* are built from words: DIGIT, LETTERS, SOME, BOL, EOL, BLANK, with
  NOT, THRU, AND, OR, concatenation and repetition (`DIGIT*3`, `*1/INFINITY`).
  Repetition doesn't back up: `LETTER*2/6 'ABC'` doesn't match `XYZABC`.
- *Macros* have their own language, which the manual calls similar to BASIC, with
  structured control statements, SCAN and MATCH, and tracing. No Rexx is needed.
- *Full-screen editing* and user-defined 3270 panels are included.
- *Mainframe-only parts* need a decision each on what they do on a PC, not on
  whether to have them: catalog and volume commands,
  migration (HSM) commands, MAIL, KERMIT, and accounting functions.

**First feature list**, from Shmuel Metz's posts of 2006-2010:

- associative ranges, such as `CHANGE 'foo' to 'bar' in 3rd AFTER 'xyz'`
  ("amazingly simple and amazingly useful")
- pattern matching with a cleaner syntax than Unix regular expressions, closer to
  Icon and SNOBOL
- a line-oriented editor with its own command language. The Rexx macro interface
  is for ISPF only

**Documentation is new too.** Merging the capabilities of NIH WYLBUR and
SuperWylbur will likely need new syntax, so we write our own manual.

**NIH manuals.** Eight, December 1980, all for NIH Extended WYLBUR:
Fundamentals, Fundamentals Reference Handbook, General Editing, Document
Formatting, Batch Processing, Command Procedures, Reference Handbook and
Master Index. Andi Tepper Klorman supplied the scans. The Reference
Handbook has a syntax diagram for every command.

**Notes for the manual: NIH and SuperWylbur syntax.** A command-by-command
chart of NIH WYLBUR (December 1980, with the differences from 1978) against
SuperWylbur 4.3 is in the tools repository,
[Wylbur-NIH-SuperWylbur](https://github.com/shmuelmetz/tools/tree/main/Wylbur-NIH-SuperWylbur).
What it means for our syntax and manual:

- Most commands are the same in both, or use different words for the same
  thing (`SAVE AS` and `SAVE INTO`, `ONE` and `SOME`, `WITHIN` and
  `BETWEEN`), or exist in only one. One syntax can accept all of these, and
  the manual can list the second word as a synonym.
- Most of the associative ranges and patterns in the first feature list above
  are in both. A series with BEFORE is written differently: NIH wants
  `3RD/1ST BEFORE 'X'` and gives lines in ascending order; SuperWylbur takes
  `1ST/3RD BEFORE 'X'` and gives them in reverse. Both can be accepted.
- Not settled by the manuals: whether `EVERY 2ND START 1ST OF 'X'` counts all
  lines in SuperWylbur, or only lines with X, as in NIH.
- `KEYWORD=value` and `KEYWORD value` are the same in both, because both
  treat `=` and comma as blanks in commands.
- The parser can recognize NIH's `FIND DSNAMES` (data sets) beside
  SuperWylbur's `FIND` (text).
- Four things have different meanings that a parser can't tell apart:
  - `NOT`, `AND` and `OR` between strings: they combine lines in NIH, and
    text within a line in SuperWylbur, which has COMPLEMENT, INTERSECTION
    and UNION for lines. `DELETE NOT 'x' IN ALL` deletes the lines without
    `x` in NIH, and nearly every line in SuperWylbur;
  - `BLANK`, `BLANKS` and `PUNCTUATION` match different characters;
  - `TO HEX n` in CHANGE;
  - the command `R`: REPLACE in NIH, RETRY in SuperWylbur.
- Forms that mean one thing under either setting: NIH's `PATTERN ( )`, and
  SuperWylbur's COMPLEMENT, INTERSECTION and UNION. The manual should use
  these in its examples.
- SuperWylbur lets a word be cut anywhere between its minimum
  abbreviation and its full length; NIH lists fixed short forms. The
  manual should state SuperWylbur's rule, list the minimums, and add NIH's
  other forms (`BKSP`, `XEQ`) as synonyms.
- Procedures: the two languages do much the same things but were designed
  apart. `%` is a comment in NIH and a substitution in SuperWylbur; a
  leading period marks a variable in NIH and a function in SuperWylbur;
  `5/2` is 2 in NIH and 2.5 in SuperWylbur. One language can't cover both.
  The Stanford and Argonne preprocessor of 1977 (`SET ESCAPE`, 30 fixed
  variables) is a third and much smaller thing, and NIH's 1980 language
  is not an extension of it.

**Decided:** all the code is new. The old data structures would not be
appropriate, and the old implementation language would not be available.

**Decided:** where the two give one text different meanings (`NOT`, `AND`, `OR`,
`BLANK`, `BLANKS`, `PUNCTUATION`, `TO HEX n`, the command `R`), SuperWylbur's
meaning is the default. One setting switches all of them to NIH's.

**Decided, and what is still open.** The two kinds are kept apart
below as framework.md section 8 asks: a requirement question says what the
program must do and is his; a design decision says how, and is ours.

- Job submission and output retrieval are part of SuperWylbur, so "at least
  SuperWylbur" includes them. **This question is not on the critical path**
  (Shmuel, 27 December 2026): the editor, the command language and the
  procedures are written without it, and nothing in them waits on the answer. On a PC with no JES, what do they act on: local
  background work, z/OS, or both?
  Whatever the answer, the submission itself is the shared execution service
  of framework.md section 4.3, which generalizes SUBMIT to a job sent to
  Hercules in another process and to a spawned Linux process (Shmuel,
  27 December 2026): Wylbur settles what a job *is* here, not how it is
  dispatched. The host-command side is ISPF's option 6 service, generalized
  the same day with capture of output.
**Decided: a procedure declares its language, and the command is
`SET NIH` or `SET SUPERWYLBUR`** (Shmuel, 27 December 2026: "option command",
then "SET [NIH|SuperWylbur]?"). Both languages are supported and a procedure
says which it is in, so procedures of both kinds run in one session.

`SET` is right for it, and better than a command of its own. It is already
Wylbur's verb for modes -- the 1977 preprocessor's `SET ESCAPE` is one -- so
the declaration reads as Wylbur rather than as something we bolted on. It also
unifies two things that were separate above: the compatibility switch already
decided, which gives `NOT`, `AND`, `OR`, `BLANK`, `BLANKS`, `PUNCTUATION`,
`TO HEX n` and `R` their SuperWylbur or their NIH meaning, is the same command
used interactively. One command, two places: in a procedure it declares that
procedure's language; typed at the terminal it sets the session's.

The declaration is part of the procedure text, not an outside setting: a
setting would be hidden state, which framework.md section 7.1 rules against,
and would not travel with a procedure carried from another system.

Design decisions this leaves to us, not requirement questions for him: what a
procedure with no `SET` is taken to be (SuperWylbur, since that is the default
already decided), whether the command's scope ends with the procedure that
carries it, the minimum abbreviations, and whether `SET NIH` typed inside a
procedure that declared the other language is an error or a local override.
### Open requirement questions (his)

- Is the 1977 preprocessor (`SET ESCAPE`) wanted? It is in neither SuperWylbur
  nor NIH Extended WYLBUR, so it is scope, not design.
- *Answered, 27 December 2026.* **Both**, and neither dispatch needs
  research: Shmuel's note that "there was an email addressing submitting a job
  to MVS under Hercules" and that "the mechanism for running a bash script
  asynchronously is well documented" settles it. A job goes either to MVS
  under Hercules, through a `sockdev` card reader on a TCP port, or to a local
  bash script run asynchronously. Both are written up in framework.md section
  4.3, with the configuration statement and who described it. What is left is
  our design: how the target is named, where output is put, how a job is
  cancelled.

### Open design decisions (ours)

- The `SET` command's details, listed above.
- How the two procedure languages are parsed: one parser with two tables, or
  two parsers behind one interface.
- Where the editor keeps its lines, and what an undo costs.

These are decided as the code is written, recorded with the reasoning, and
marked as ours.

[`wylbur.cls` and `wylbur.py`](https://github.com/shmuelmetz/tools/tree/main/src)
decode and encode WYLBUR edit-format blocks. Claude (Opus 5.5) wrote them from
Gerhard Postpischil's ז״ל published code (CBT File 860), so they are not
clean-room work. Keep them as a separate, credited component.
