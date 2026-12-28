# ISPF-compatible environment for the PC

Reorganized by Claude (Opus 5.5), 13 December 2026, from the ChatGPT proposal,
with the missing functions added. Shared matters are in
[framework.md](../framework.md). The inventory comes from the z/OS 3.2 ISPF
manuals, and includes everything that isn't clearly irrelevant on a PC.

Manuals: User's Guide Vol I SC19-3627-70 and Vol II SC19-3628-70, Edit and Edit
Macros SC19-3621-70, Services Guide SC19-3626-70, Dialog Developer's Guide
SC19-3619-70, Dialog Tag Language SC19-3620-70, Planning and Customizing
GC19-3623-70.

## 1. Purpose

A full-screen environment for development, file management, commands and dialogs
that behaves like ISPF and uses modern displays. Keep ISPF's conventions where
practical, and document the differences.

**Scope (decided):** everything in ISPF that isn't tied to CMS or TSO, except SCLM,
with Unicode support.

## 2. Settle first

1. **Data model.** How data sets, members, statistics, concatenations and ENQ
   map to PC files, and where RECFM, LRECL and the code page are kept.
2. **Platforms.** Decided: Linux, macOS, Windows, BSD, in that order; ArcaOS only
   once it has ooRexx 5.3 or an equivalent.
3. **Display: drawn by the program itself.** Nothing in the project depends
   on a 3270 terminal, an emulator or a telnet-3270 server; that dependence
   was excluded at the start (Shmuel, 17 December 2026: "They're not 3270
   screens"). What the 3270 contributes is screen geometry: its model sizes
   are sizes we handle, with 24 by 80 not the basis of the design and custom
   geometries beside them (section 4). The dialog manager owns the drawing:
   see the dependency below.

4. **The dialog manager comes first.** "ISPF/PDF EDIT is dependent on the
   dialog manager" (Shmuel, 27 December 2026). EDIT is a dialog: it uses
   panels, the variable pool, messages and the service calls, and its macros
   reach ISPEXEC services. So the dialog architecture and its interfaces are
   established before EDIT is written, and the phases below are in that order
   for that reason. Dialog Test, in phase 3, is a development tool rather
   than a prerequisite, but it is what makes panels and variables debuggable,
   so it is not deferred past the first applications.
5. **Compatibility.** Existing panels, skeletons and tables should work unchanged
   once converted from EBCDIC. TSO/E functions (ALLOC, OUTTRAP, LISTDSI, SYSDSN)
   are outside the scope, so execs that use them need changes. Command output
   is captured with ooRexx's `ADDRESS ... WITH`, which is better than OUTTRAP
   (Shmuel, 16 December 2026). Some TSO/E commands come with ooRexx itself
   (noted by Shmuel the same day): its HostEmu environment (`::requires
   "hostemu" LIBRARY`) has EXECIO, a subset with DISKR and DISKW and a file
   name in place of a DDNAME, and HI, TS and TE (ooRexx 5.2 `rexxextensions.pdf`,
   chapter 2). That EXECIO is for carrying existing execs over; ooRexx has its
   own stream I/O (the LINEIN, LINEOUT, CHARIN, CHAROUT and STREAM built-in
   functions and the Stream class), which
   new code uses instead.
5. **Remote z/OS files and jobs:** in scope or not?

## 3. EDIT, VIEW and BROWSE

One editor engine serves EDIT and VIEW.

| | Change data on screen | SAVE | END | Priority |
|---|---|---|---|---|
| EDIT | yes | yes | follows the AUTOSAVE setting | 1 |
| VIEW | yes | refused; CREATE keeps the changes | nothing is saved | 1 |
| BROWSE | no | no | nothing to save | 2 |

**VIEW is EDIT with SAVE disabled.** All other commands, macros, models and
profiles work in it. ISPF itself calls option 1 View, and offers Browse as a
choice there. BROWSE is still worth having for files too big to load.

**Primary commands:** AUTOLIST, AUTONUM, AUTOSAVE, BOUNDS, BROWSE, BUILTIN,
CANCEL, CAPS, CHANGE, COMPARE, COPY, CREATE, CUT, DEFINE, DELETE, EDIT, EDITSET,
END, EXCLUDE, FIND, FLIP, HEX, HIDE, HILITE, IMACRO, LEVEL, LF, LOCATE, MODEL,
MOVE, NONUMBER, NOTES, NULLS, NUMBER, PACK, PASTE, PRESERVE, PROFILE, RCHANGE,
RECOVERY, RENUM, REPLACE, RESET, RFIND, RMACRO, SAVE, SETUNDO, SORT, SOURCE,
STATS, SUBMIT, TABS, UNDO, UNNUMBER, VERSION, VIEW

**Line commands:** ( ) < > A AK B BK BOUNDS C COLS D F HX I L LC M MASK MD O OK
R S TABS TE TF TS UC X, with their block and repeat forms, and user line
commands from a command table

**Macro-only commands and assignments:** BLKSIZE, CHANGE_COUNTS, CURSOR,
DATA_CHANGED, DATA_WIDTH, DATAID, DATASET, DISPLAY_COLS, DISPLAY_LINES, DOWN,
EXCLUDE_COUNTS, FIND_COUNTS, FLOW_COUNTS, INSERT, LABEL, LEFT, LINE, LINE_AFTER,
LINE_BEFORE, LINE_STATUS, LINENUM, LRECL, MACRO, MACRO_LEVEL, MACRO_MSG,
MASKLINE, MEMBER, MEND, PROCESS, RANGE_CMD, RECFM, RIGHT, SAVE_LENGTH, SCAN,
SEEK, SEEK_COUNTS, SESSION, TABSLINE, TENTER, TFLOW, TSPLIT, UP, USER_STATE,
VOLUME, XSTATUS

**Also:** labels, picture strings and regular expressions in FIND and CHANGE,
edit profiles, initial and recovery macros, edit recovery, and edit models with
user-defined classes. Models and macros are separate facilities.

**Wish list**, from Shmuel Metz's posts of 2007-2010 about ISPF. Not decided:

- regular expressions with look-ahead, look-behind and named captures, and
  matched substrings usable in the CHANGE replacement
- XEDIT's SET PENDING, and its programmable prefix commands

**Clipboard:** stream and block copy and paste with the desktop, on GNOME, KDE
and any other platform chosen. An option pastes into the data columns only and
leaves the sequence numbers alone. CUT and PASTE keep ISPF's named clipboards.

**Added: REFLOW** (Shmuel, 15 December 2026), a primary command and macro
command not in ISPF:

    REFLOW [first last] [left right]

It reflows the paragraphs from line `first` to line `last` so the text fills
columns `left` through `right`, as the TF line command does within the bounds.
`first` and `last` are labels (.A, .ZFIRST ...), as in other range operands;
`left` and `right` are column numbers. Proposed by Claude, not yet decided: the
range defaults to the whole file and the columns to the current BOUNDS; line
numbers are accepted as well as labels; X and NX limit it to excluded or
unexcluded lines, as in CHANGE; paragraphs are split as TF splits them, at blank
lines and at a change of indentation. Text outside `left` and
`right` is left alone. UNDO reverses it, like any other change.

**Added: regular expression syntax** (Shmuel, 15 December 2026). An option
chooses how an R'...' string (RC'...' for a case-sensitive search) is read in
FIND, CHANGE and EXCLUDE, and in their macro forms. ISPF syntax (1) is
required; TSPF (2) and PCRE2 (3) are added choices on top of it:

1. **ISPF**: as z/OS ISPF reads it. Per Edit and Edit Macros (z/OS 3.2,
   "Regular expressions (string, string1)", pp. 48-50), ISPF compiles the string
   with the C library's regcomp as an extended regular expression and lists
   `.` `*` `?` `+` `|` `\` `[...]` `[^...]` `{m,u}` and `( )`; it documents no
   back references. "Regular expressions cannot be used for string2 for a
   CHANGE command", so the replacement is plain text. ISPF sets the C locale
   from the terminal's code page so that brackets are read correctly; here
   the text is Unicode, so that step isn't needed.
2. **TSPF**: as Tritus SPF 1.2.8 reads it (REGX_TUT.DOC and REGX_QR.DOC,
   31 October 1994). Its own syntax, not POSIX:
   - `!` switches case sensitivity, anywhere in the pattern; the profile's
     case setting is ignored. Case-sensitive by default.
   - `{ }` is a match group, numbered for the replacement; `( )` only groups.
   - `< >` match the start and end of a word (a word is delimited by blanks
     or the ends of the line), like FIND's PREFIX, SUFFIX and WORD.
   - `^ $ . [ ] [^ ] * + ? |` as usual; `?` may follow a parenthesized group.
   - Escapes: `\a \b \f \n \r \t`, `\d###` decimal, `\x##` hex, `\###`
     octal, `\` before a special character.
   - `\c` in either string places the cursor there after FIND or CHANGE.
   - The replacement may itself be an R string, where `\1` to `\9` insert
     the match groups (so octal `\100` to `\377` aren't available there), and
     it may be used with a string1 that isn't a regular expression.
   - Matching sees only the data portion: sequence fields and trailing blanks
     are excluded. A quote that matches the delimiter is doubled.
3. **PCRE2**, with named groups usable in the search pattern and in the
   CHANGE replacement string. In the pattern, PCRE2 itself supports named groups
   and named back references: `(?<name>...)` with `\k<name>`, `\k'name'`,
   `\k{name}`, `\g{name}` or `(?P=name)`. The
   replacement uses pcre2_substitute's extended syntax: `$1` or `${1}` for a
   numbered group, `$name` or `${name}` for a named one, and
   `${name:+found:not found}` for conditional text.
   Also Perl's `$+{name}` (Shmuel, 15 December 2026). PCRE2 itself (10.49)
   reads `$+` as the highest-numbered group that matched and the `{name}` after
   it as literal text, so accepting `$+{name}` is a documented difference
   from PCRE2. Perl's `%+`, the named groups of the most recent successful
   match, becomes a macro facility: after a successful FIND or CHANGE with an
   R string, a macro can get each named group's text by name.

The option is kept in the edit profile, like CAPS and NULLS, so each file type
keeps its own; EDITSET and the edit settings panel set its default. Search-For
(3.14) takes the same option. Existing code: `pcre2.cls` and `rxpcre2` in the
tools repository (written by Claude (Opus 5.5)) compile and match, but have no
substitution yet.

**From TSPF, candidates to adopt** (Tritus SPF 1.2.8 README.DOC and
TSPFDM.DOC, 31 October 1994; not yet decided):

- Edit: NFIND, NEXCLUDE and (macro only) NSEEK, for lines that don't contain
  the string; the X and NX operands on CUT, CREATE, REPLACE and PRINT; SORT
  with C (case-sensitive) and T (case-insensitive) keys (A, D, AC, AT, DC, DT);
  END ALL and CANCEL ALL.
- Macros: `ISREDIT (stem.) = LINES range`, to get many lines in one call.
- Edit profile aliases: a file of filename patterns and profile names, so
  that many file types share one profile.
- File lists: named lists of files (MAKELIST, LOL) that can be edited as
  files; INCLUDE and EXCLUDE by name pattern, each pushing a new list;
  SEARCH and SEARCHC (with counts) within a list; RECALL of recently edited
  files; line commands C, M, G (run), X and O (export); a select-all.
- Utilities: a file search panel and a text search panel across drives and
  subdirectories, with exclusion patterns and an option to look inside PDS
  members; copy and move of directory trees; directory delete with its own
  confirmation.
- Start-up: initial commands on the command line (`/C`, with the command
  delimiter), an initial macro (`/I`), and Rexx exits run at start-up and
  shutdown.
- Environment variables (`%name%`) substituted in file names and paths.
- Panels: FIRSTPOS(DATA), so a field's attribute octet doesn't take a screen
  position; MAXLEN(n), an input field that scrolls past its width.
- HELP with a command name and command group (edit, file list, browse ...).
- MONITOR (MONITOR.DOC): up to ten rows pinned under the header, outside
  scrolling, each showing up to ten named values. The values are profile
  items, or counts such as FIND_COUNTS, CHANGE_COUNTS and EXCLUDE_COUNTS.
  `MONITOR n names` sets row n, and RESET MONITOR clears all rows.
- PROFDATA: chooses which items the PROFILE lines show.
- Edit profile items from TSPF's list (MONITOR.DOC, Appendix M):
  - Separate input and output record format, character set, record delimiter,
    Ctrl-Z handling and tabs (IRECFM/ORECFM and so on), so a file can be
    converted when it is saved.
  - Backup on save (BAK, BAKDELSV).
  - Up to four highlight strings, each with its own columns and
    foreground/background colors (HSTR1-4, HCOL, HCLRF, HCLRB).
- A table of user foreground tools (TUFGND12.TXT): each entry has a name, a
  description, a command and an argument template with variables such as
  &ZEDFQNM (the edited file's full name). A simple model for option 4 tools
  outside the standard compilers.
- From TSPF's option menus (panels in TPANEL12.PDS):
  - **Primary menu:** C, a summary of changes in this release; 5, system
    information: OS, machine, processor, video type and size, active code page,
    and the PF keys available.
  - **Utilities:** X, a display of character sets and translate tables (ASCII,
    and EBCDIC text and binary).
  - **Settings (option 0) as a menu:** terminal, printers, keyboard,
    start-up options, colors, edit profiles, and date and time formats.
    - Terminal: the command delimiter, the maximum number of logical screens,
      cursor sizes, and whether the cursor wraps at the split line.
    - Logical printers: name, description, device or file, a Rexx program or
      a foreground tool to drive it, append, form feeds, setup and reset
      strings (with \x## escapes), a substitute for unprintable characters,
      and page length and line width.
    - Keyboard: key definitions by group (F keys, Alt, Ctrl, keypad, grey
      keys, left and right Alt and Ctrl), typematic rate, and recording of
      keyboard macros.
    - Edit profiles: a list of all profiles, to display, change, lock or
      delete them.
    - International date and time formats.
  - **Edit entry panel:** an exit macro beside the initial macro; the profile
    name (by default the file extension); a maximum LRECL.
  - **Edit profile definition:** input and output each get a record format
    (data, fixed, header, varying), a character set (ASCII or EBCDIC), a
    record delimiter (CR, LF, CRLF, LFCR, auto or hex), an end-of-file
    character and tab handling. A memory model and right padding are set too.
  - **Copy/Move, File Search and Text Search:** names to exclude, a choice to
    include subdirectories (and to create the target tree), PDS members
    searched or treated as one file, and occurrence counts.
  - **File list line commands:** B, C, D, E, G (run), I (information), M, O
    (export), P (print), R, S, U (user-defined), V, X.
  - **Foreground tool definition:** name, description, program, arguments and
    working directory, with %EnvName% for environment variables and &&name for
    pool variables.
  - **Dialog test:** a switch between test and production panel libraries,
    shown as the search order.
- From TSPF's stored tables and variable pools (the .VP, .LPD, .LOL and .EPR
  files):
  - The profile alias table (TEPRAL12.VP) also records which profiles have
    color mapping.
  - The recall list of edited files (TRCALL12.VP) is kept between sessions.
  - A logical printer definition (.LPD) also holds a header and footer and
    the top, bottom, left and right margins, which the first definition panel
    doesn't show.
  - A PDS member is named in a path as file[member]. The delimiters are a
    setting (ZMBRDLM), used in file lists such as TPANEL12[*.PAN].
  - Each saved file list (.LOL) is a description followed by file patterns.

The goal is ideas, not compatibility with TSPF (decided 2026-12-15): no TSPF
file formats are read, and its other manuals aren't needed. Syntax may be taken
from the TSPF doc files. Where they give none, or where theirs doesn't fit, new
syntax is invented and marked "Proposed by Claude, not yet decided". The
highlight strings and the tool table, for example, are known only by their
profile item names and file layout. Sources read: all its .DOC and .TXT files,
and the menus and entry panels in TPANEL12.PDS, whose
text is stored uncompressed (its file format wasn't decoded).

**From lspf, candidates to adopt** (checked 16 December 2026; ideas only,
since lspf is GPL; sources: its doc/Notes, doc/Panels, ChangeLog and README,
and the comparison in [lspf-vs-ispf.md](lspf-vs-ispf.md)). Not yet decided.
Only items that ISPF lacks belong here; each still needs checking against the
z/OS manuals, since some of lspf's "differences with ISPF" are ISPF features done
another way (ISRDDN and the 3.16 table utility, for example, are ISPF's own):

- Each application runs in its own thread, so a failing dialog ends only
  itself, not the logical screen. Under CONTROL ERRORS RETURN the caller gets
  ZRC 20, ZRSN 999 and ZRESULT "Abended" (Notes 16).
- Field history: the panel variable `.HIST` names fields whose entered values
  are kept; ZHISTORY with the cursor on such a field shows them in a scrollable
  list to pick from; CONTROL HISTORY UPDATE or NOUPDATE (Notes 37, ChangeLog).
- Field expansion: a )FIELD entry runs a program for the field under the
  cursor (FIELDEXC, or Tab away from its first column) and replaces the field
  with the program's ZRESULT when ZRC is 0 (Notes 14).
- A )INCLUDE section, anywhere in a panel, to pull in common source such as
  pull-down definitions (Notes 11).
- ACTIONBAR in )BODY, choosing which pull-downs appear and in what order
  (Notes 22); ACTIONS with a choice number, such as `ACTIONS M 3` (Notes 27).
- In the editor: a BACKUP profile mode, and highlighting for more languages
  (bash, rust and others) (ChangeLog). Its extra line commands (T, TJ, TR, TX,
  W, SI, XI, MN) aren't described in its documentation; reading their code
  would be the next step.

**From SPFLite, candidates to adopt** (checked 16 December 2026; ideas only,
since SPFLite is GPL v3; sources: spflite.com Features, PrimaryCommands,
LineCommands, FAQ and ChangeLog pages, release 3.3.26055 of 24 February 2026).
Not yet decided. Only things the SPFLite site presents as its own extensions
are listed; each still needs checking against the z/OS manuals:

- Negative forms: NFIND, NEXCLUDE, NSHOW, NFLIP (lines that don't match).
- Line tags (TAG, and the T/TT line commands) and user lines (ULINE, REVERT,
  with U/UU and V/VV), for marking lines and backing out changes to them.
- JOIN and SPLIT by a string, and the TS line command.
- Trim, truncate and pad lines: TL, TR, PL.
- Sentence case and title case (SC, TC), beside UC and LC.
- Text commands: ALIGN, APPEND, PREPEND, GLUEWITH, ENUMWITH, MINLEN.
- Line-command extensions: copy or move after or before every nth line of a
  block; a `&` suffix that keeps the line command for reuse; X and NX operands
  on many more primary commands.
- A regular-expression test command (TEST), SPELL, and Power Type (PTYPE).
- MEDIT, several files in one edit session; timestamped BACKUP; saving every
  n changes; the edit STATE kept between sessions.

## 4. Screens

- The geometries of all 3270 models, plus custom geometries. 24 by 80 is not the
  basis of the design.
- Session size and viewport size are separate. The viewport is never larger, and
  scrolls in both directions when it is smaller.
- Up to four visible partitions, with no nesting. The number of logical screens
  is a separate and larger limit.
- Partitioning with **SPLIT** and **SPLITV**. Shmuel found them useful on a 3290;
  they keep related work together, where multiple windows hide things.
- Pop-up windows, action bars, point-and-shoot, function key areas, and colors.
- Enter and newline as separate keys, as on a 3270 (part of ISPF). Which PC
  keys send them is configurable, with defaults such as right Ctrl or keypad
  Enter for Enter and Return for newline, as in TSPF (TINSCMPL.DOC).

**System commands:** ACTIONS, AUTOTYPE, BACKWARD, BOTTOM, CANCEL, CMDE, COLOR,
CRETRIEV, CUAATTR, CURSOR, DOWN, DSLIST, DTEST, END, ENVIRON, EPDF, EXHELP, EXIT,
EXPAND, FKA, FORWARD, HELP, KEYLIST, KEYS, KEYSHELP, LEFT, LIST, LOG, MSGID, NOP,
NRETRIEV, PANELID, PFSHOW, PRINT, PSCOLOR, RCHANGE, REFLISTD, REFLISTL (and the
other REF commands), RESIZE, RETF, RETP, RETRIEVE, RETURN, RFIND, RIGHT, SAREA,
SCRNAME, SETTINGS, SPLIT, SPLITV, START, SWAP, SWAPBAR, SYSNAME, TOP, TSO,
TSOCMD, TUTOR, UDLIST, UP, USERID, WINDOW, ZCLRSFLD, ZKEYS

**Also:** command tables (system, site, user and application), the jump function
(`=3.4`), keylists, reference lists and personal lists.

## 5. Dialog services

| Group | Services |
|---|---|
| Display | DISPLAY, TBDISPL, ADDPOP, REMPOP, SETMSG, GETMSG, PQUERY |
| Select and control | SELECT, CONTROL |
| Variables | VGET, VPUT, VERASE, VDEFINE, VDELETE, VCOPY, VREPLACE, VRESET, VMASK, VSYM |
| Tables | TBADD, TBBOTTOM, TBCLOSE, TBCREATE, TBDELETE, TBEND, TBERASE, TBEXIST, TBGET, TBMOD, TBOPEN, TBPUT, TBQUERY, TBSARG, TBSAVE, TBSCAN, TBSKIP, TBSORT, TBSTATS, TBTOP, TBVCLEAR, QTABOPEN |
| File tailoring | FTOPEN, FTINCL, FTCLOSE, FTERASE |
| Edit, view and browse | EDIT, VIEW, BROWSE, EDREC; EDIF, VIIF, BRIF and EDIREC for a program's own data |
| Libraries | LIBDEF, QLIBDEF, QBASELIB, LMINIT, LMFREE, LMOPEN, LMCLOSE, LMGET, LMPUT, LMQUERY, LMERASE, LMRENAME, LMPRINT, LMCOPY, LMMOVE, LMCOMP |
| Members | LMMADD, LMMDEL, LMMDISP, LMMFIND, LMMLIST, LMMREN, LMMREP, LMMSTATS, MEMLIST, GENLIST |
| Data set and directory lists | LMDINIT, LMDLIST, LMDDISP, LMDFREE, DSINFO, DIRLIST |
| Other | LOG, LIST, TRANS, QUERYENQ |

Called from Rexx through `ADDRESS ISPEXEC`, and from compiled programs through
ISPLINK and ISPEXEC.

**Panels:** the sections ABC, ABCINIT, ABCPROC, AREA, ATTR, BODY, CCSID, END,
FIELD, HELP, INEXIT, INIT, LIST, MODEL, PANEL, PNTS, PROC and REINIT; dynamic and
scrollable areas; panel Rexx; preprocessed panels (ISPPREP); DTL
as the second way to define panels.

**Skeletons:** BLANK, CM, DEFAULT, DO, DOT, ELSE, ENDDO, ENDDOT, ENDREXX, ENDSEL,
IF, IM, ITERATE, LEAVE, NOP, REXX, SEL, SET, SETF, TB, TBA

**Variable pools:** function, shared and profile, with the system variables.

**Dialog Test (option 7)** is required: functions, panels, variables, tables,
log, services, traces and breakpoints, plus the panel and file tailoring traces.

## 6. Utilities (option 3)

| Option | Function | On the PC |
|---|---|---|
| 3.1 | Library | yes |
| 3.2 | Data set: allocate, rename, delete, information | yes |
| 3.3 | Move/Copy | yes |
| 3.4 | Data set list | yes, and for directories; first priority |
| 3.5 | Reset statistics | yes |
| 3.6 | Hardcopy | print or PDF |
| 3.8 | Outlist | replaced by the job output viewer |
| 3.9 | Command tables | yes |
| 3.11 | Formats (for double-octet data) | later |
| 3.12, 3.13 | SuperC and SuperCE | yes |
| 3.14, 3.15 | Search-For and Search-ForE | yes |
| 3.16 | Tables | yes |
| 3.17 | z/OS UNIX directory list | combined with 3.4 |

**Also:** settings (option 0), the workplace (option 11), tutorial and help, and
an equivalent of ISRDDN showing allocations and search order.

**Added: mainframe and archive formats** (Shmuel, 15 December 2026). EDIT, VIEW,
BROWSE, the data set list (3.4) and Move/Copy (3.3) work on these as on any
library:

| Format | What it holds | Write back | Existing code (written by Claude (Opus 5.5)) |
|---|---|---|---|
| WYLBUR edit format | A data set or member, with WYLBUR line numbers | yes | `wylbur.cls`, `wylbur.py` (tools) decode and encode |
| XMIT (NETDATA) | A PDS unloaded by IEBCOPY, or a sequential data set | yes | `xmiread`, `xmiwrite` (tools) |
| ZIP | Members | yes | none yet |
| tar, and tar compressed with gzip, bzip2 or xz | Members | yes | none yet |
| 7z | Members | yes | none yet |
| TERSE (AMATERSE, TRSMAIN) | A sequential data set or a PDS, compressed | PACK yes; SPACK later | none yet |
| AWS virtual tape | Tape files with their labels | no, for now | `xmiread` reads it |
| FDR dump | A disk volume | no | `fdrread` (tools) |

These are shown as libraries: an XMIT file or archive as a PDS, a tape or dump
as a list of data sets. Statistics, RECFM and LRECL are taken from the file where
it holds them.

**Write back** (Shmuel, 15 December 2026: "write back for anything that's easy").
The archive formats come from one library, libarchive (BSD license, so it fits
MIT), which reads and writes ZIP, tar with its compressions, and 7z; WYLBUR and
XMIT have encoders already. TERSE: reading follows IBM's tersedecompress (Apache 2.0,
so it may be used with notice in a program under the MIT license), which handles PACK and SPACK,
F and V records, sequential and PDS. Nothing compatible writes TERSE: terselib
does, but it is GPL-3.0-or-later. PACK is LZW and easy to write; SPACK (LZMW) is
harder, so it comes later. Our output is checked with tersedecompress, and with
AMATERSE when there is a z/OS system to try it on. AWS isn't easy: a changed tape file means
rewriting every block after it, with its labels. FDR is a disk image, and
writing it means allocating tracks; it stays read-only.

**Compress, under option 3** (same date). Saving a member works as in a PDS:
where the format allows it (ZIP, plain tar), the new copy is appended and the
old one left behind, so a save is quick. Compress rewrites the file without the
dead copies. It is action C in 3.1 and line command Z in 3.4, as for a PDS.
Formats that can't be appended to (compressed tar, 7z, XMIT, WYLBUR) are
rewritten on each save, so Compress has nothing to do for them.

Reading comes first. The existing tools are in ooRexx and Python; the program
reuses their record layouts, not their code. XMIT and WYLBUR come before the
archives, because the old tapes and libraries being recovered are in those
formats.

## 7. Commands and jobs

**Option 6** keeps a list of previous commands. Session Manager functions are
built in: keep, search, scroll and redisplay input and output; edit and reuse
earlier input; interrupt a running command. **START** is required.

Option 6 and the TSO command are generalized to the host environment, with
capture of output (Shmuel, 27 December 2026). What the user types there is a
command of the system the program runs on -- a shell command on Linux, macOS
and BSD, a cmd or PowerShell command on Windows -- and its output is captured
and shown in the same Session Manager log, scrollable, searchable and
available to a macro. The capture is ooRexx's `ADDRESS ... WITH` (section 2),
so a Rexx macro can issue a host command and read its lines without OUTTRAP.
The point is a usable working environment rather than an ISPF look-alike: the
user stays in the ISPF command line and still reaches grep, make and git.

Settled with it: how the host environment is named (the TSO and TSOCMD
commands keep their names for compatibility, and a neutral name is wanted for
the same service), what the return code is, where standard error goes, and
what happens to a command that reads from the terminal. A submitted job is a
different service -- see framework.md section 4.3, which generalizes SUBMIT to
Hercules in another process and to a spawned Linux process.

**Foreground (4) and background (5)** panels for Ada, assembler, C, C++, COBOL,
Fortran, NetRexx, Pascal and PL/I, as well as binding, DTL conversion and
SCRIPT. Assembler, SCRIPT and DTL weren't in the original list. The compiler
command, options, libraries and output are configurable, and adding a language
needs no change to the program.

ooRexx is interpreted, so it needs no compile panel. An optional one could run
`rexxc`, which produces a tokenized program.

**Added: a job facility.** Background work needs a queue, status display, output
viewer, cancel and purge. The original had the panels but nothing behind them.

**Not on the critical path** (Shmuel, 27 December 2026): job submission.

*Claude's reading, not his words, and open to correction:* his line "option
command" in that message was his answer to the Wylbur procedures question --
a procedure declares its language with an OPTION command -- and was filed
here in error. What stands on his authority is that job submission is off the
critical path; that the command option, option 6 with the TSO and TSOCMD
commands, is therefore the live service of this section follows from it, and
so does its place in phase 2, but he did not say either in so many words. Submission, the queue and the output
viewer follow when they follow; nothing in the editor, the dialog manager or the
utilities waits on them. A spool display of the SDSF kind is out of scope
altogether: see section 10.

## 8. Languages and macros

**Decided:** develop with the ooRexx 5.3 beta, and support Regina and NetRexx as
options.

| Language | Role | How it connects |
|---|---|---|
| ooRexx 5.3 | Primary, and the only one our own code needs | `RexxCreateInterpreter`: one instance for each logical screen |
| Regina | Optional, for classic Rexx macros | Classic API (`RexxStart`, subcommand handlers) |
| NetRexx | Optional, for macros and for writing programs | Java: compiled classes, or its script engine (JSR 223) |

**Regina** costs little if it is planned for now. Write the handlers for
`ADDRESS ISREDIT`, `ADDRESS ISPEXEC` and the like once, to the classic calling
convention. Regina calls them directly, and ooRexx reaches the same handlers
through its `REGISTERED_ENVIRONMENTS` option. Both libraries define functions
with the same names, such as `RexxStart`, so load the chosen one at run time and
don't link to both.

**NetRexx** costs more. It runs on Java, so it needs a Java bridge to the editor
and dialog services, and Java itself must stay an optional requirement. Put it
after the ooRexx interface is stable. Compiling NetRexx programs from the
foreground panels is separate and needs no bridge.

Rules for all three: classic Rexx macros run unchanged; a macro's language is
stated or configured, never guessed; and no basic function needs Regina or Java.

## 9. Source management

Git is the base, with member statistics, promotion and builds layered on top.
SCLM's goals count, but its design doesn't.

## 10. Left out

- SCLM (option 10)
- Whatever is tied to TSO or CMS: the TSO commands and TSO/E functions themselves.
  Option 6 and the TSO and TSOCMD commands run the PC's own commands instead.
- Nothing to act on when the files are on a PC: z/OS file system mounts, ACLs,
  auditing and UID 0 switching, and the VTOC display
- IBM products (option 9), which is a menu of separate products
- **SDSF** (Shmuel, 27 December 2026). The spool: held and running jobs, the
  display of another user's output, the operator commands and the device and
  printer panels. The job facility of section 7 keeps a status display and an
  output viewer for the work this program itself started, which is a smaller
  thing and is not a reimplementation of SDSF.

Back in scope, at low priority: the graphics services (GRINIT, GRTERM, GRERROR),
with something in place of GDDM; the PRINTG commands; and configurable panels for
older compilers.

## 11. Phases

1. Data model, screens, variables, messages and panels
2. EDIT and VIEW with Rexx macros; data set and member lists; the command
   option (option 6 and the TSO and TSOCMD commands) with captured output
3. Tables, skeletons, the other services and Dialog Test
4. The foreground and background panels
5. SuperC, Search-For, BROWSE for very large files, DTL and the workplace
6. Job submission, the queue and the output viewer

Job submission moved down by his ruling of 27 December 2026 that it is off the
critical path. Moving the command option up to phase 2 is Claude's inference
from that, not a ruling of his: see section 7.

Before starting, look at SPFLite, SPF/SE, uni-SPF and ISPF for MVS 3.8 as prior
art. Their current state has not been checked.

**lspf** (checked 15 December 2026, https://github.com/daniel64/lspf): an ISPF
Dialogue Manager for Linux, in C++, with ncurses in a terminal. It has panels
(with `*REXX` and PANEXIT), tables and table displays, file tailoring, split
screen, command tables, keylists, an editor with EDIT, VIEW and BROWSE, edit
macros in ooRexx or C++, a file list, a compare utility and SRCHFOR (through
grep). Rexx is ooRexx only (tested with 4.2 and 5.1), and optional. It has no
XMIT, WYLBUR, tape or archive support, and no RECFM or LRECL outside the editor; no 3270, and
Unicode isn't mentioned. Linux only; the author suggests Docker where it won't
compile, such as on a Mac. 180 commits, last on 30 May 2025; no releases. The
README calls it an exercise in learning C++ and says there is "a lack of
applications".

- **License: GPL version 2 or later** (file headers; author Daniel John Erdos). Our project is MIT, so lspf's code can't be copied in.
  Reading it for design, and running it to compare behavior, is fine.
- **Useful to us:** proof that ISPEXEC and edit macros work through the ooRexx
  native API; its panel parser and table services show how much of the panel
  language a terminal program can carry; it is a reference to test our behavior
  against.
- **Not checked:** its ChangeLog, doc directory and wiki; whether it has Dialog
  Test or ISREDIT by that name; how it maps data sets and members to files.


Compared area by area with z/OS 3.2 ISPF in [lspf-vs-ispf.md](lspf-vs-ispf.md).
