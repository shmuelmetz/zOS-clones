# Wylbur for the PC

Draft by Claude (Opus 5.5), 13 December 2026. A separate project: the only things
it shares with ISPF and DCF are the decisions in [framework.md](../framework.md).

**Decided:** at least SuperWylbur. It is the minimum, not the limit.

Not yet a proposal, but the manuals needed to write one are now at hand.

| Version | Use here |
|---|---|
| SuperWylbur | The minimum set of functions. Clean room only |
| NIH WYLBUR | Public domain. Used for its functions; the February 1978 manual is on Bitsavers |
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
  lines. COMPLEMENT, INTERSECTION and UNION combine sets of lines.
- *Patterns* are built from words: DIGIT, LETTERS, SOME, BOL, EOL, BLANK, with
  NOT, THRU, AND, OR, concatenation and repetition (`DIGIT*3`, `*1/INFINITY`).
  Repetition doesn't back up: `LETTER*2/6 'ABC'` doesn't match `XYZABC`.
- *Macros* have their own language, which the manual calls similar to BASIC, with
  structured control statements, SCAN and MATCH, and tracing. No Rexx is needed.
- *Full-screen editing* and user-defined 3270 panels are included.
- *Mainframe-only parts* need a decision each: catalog and volume commands,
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

**Notes for the manual: NIH and SuperWylbur syntax.** A command-by-command
chart of NIH WYLBUR (1978 manual) against SuperWylbur 4.3 is in the tools
repository, [Wylbur-NIH-SuperWylbur](https://github.com/shmuelmetz/tools/tree/main/Wylbur-NIH-SuperWylbur).
What it means for our syntax and manual:

- Almost all of NIH's commands are the same in SuperWylbur. The rest are
  absent from it, so they can be added without changing any SuperWylbur
  command.
- Four differences can be told apart by the parser, so both forms can be
  documented as one syntax:
  - NIH's instance lists (`'C' (2)`);
  - NIH's `FIND DSNAMES` (data sets), against SuperWylbur's `FIND` (text);
  - NIH's `SAVE name` and `USE name`, against SuperWylbur's `INTO` and
    `FROM`;
  - `KEYWORD=value` beside `KEYWORD value`.
- Only four short forms mean different things in the two: `SH`, `OUT`,
  `REM`, `NUM`. The manual needs one table of short forms, with a note on
  these four and how a user chooses between them.
- SuperWylbur lets a word be cut anywhere between its minimum
  abbreviation and its full length; NIH lists fixed short forms. The
  manual should state SuperWylbur's rule and list the minimums.
- Procedures: NIH's own (*Wylbur Command Procedures*, December 1980) are
  not on line, and that manual may describe the original NIH WYLBUR
  rather than NIH's rewrite. The Stanford/Argonne preprocessor of 1977 is a small
  add-on: text substitution with an escape character the user picks
  (`SET ESCAPE`), 30 fixed variables, `SET VALUE`, `READ`, and
  `IF (...) command`. SuperWylbur's macro language does all of that with
  `%`, `LET`, named variables and structured statements. The manual can
  describe SuperWylbur's language as the one language and list the old
  forms it also accepts; the choice to make is whether to support
  `SET ESCAPE`, or ask old procedures to be converted to `%`.

**Decided:** all the code is new. The old data structures would not be
appropriate, and the old implementation language would not be available.

**Decide:**

- Job submission and output retrieval are part of SuperWylbur, so "at least
  SuperWylbur" includes them. On a PC with no JES, what do they act on: local
  background work, z/OS, or both?

[`wylbur.cls` and `wylbur.py`](https://github.com/shmuelmetz/tools/tree/main/src)
decode and encode WYLBUR edit-format blocks. Claude (Opus 5.5) wrote them from
Gerhard Postpischil's ז״ל published code (CBT File 860), so they are not
clean-room work. Keep them as a separate, credited component.
