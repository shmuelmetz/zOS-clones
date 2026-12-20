# lspf compared with z/OS 3.2 ISPF

Written by Claude (Opus 5.5), 15 December 2026.

**lspf side:** the GitHub master branch of https://github.com/daniel64/lspf,
last commit 30 May 2025. Read: README, INSTALL, ChangeLog, doc/Notes (its own
list of 37 differences from ISPF), doc/Services, doc/fTailor, and the source of
the ISPEXEC dispatcher (src/ispexeci.cpp), the editor's command tables
(src/Apps/pedit01.h), the panel parser (src/pPanel1.cpp, pPanel2.cpp), file
tailoring (src/pFTailor.cpp) and Dialog Test (src/Apps/pdlgtst.cpp). "Not found"
below means not in those files; a few things could be handled elsewhere.

**ISPF side:** the inventory in [ispf.md](ispf.md), taken from the z/OS 3.2
manuals listed there.

**Author and license:** Daniel John Erdos (copyright lines in the source);
GPL version 2 "or (at your option) any later version", per the file headers.

## Summary

lspf has the core of the dialog manager: variables, tables, panels, messages,
command tables, keylists, split screen, ENQ, and a large editor with ooRexx
macros. It is weakest in file tailoring, the library services (LM*), Dialog
Test, the utilities, and anything tied to mainframe data: there are no RECFM,
member statistics or mainframe file formats, and no 3270.

## By area

| Area | z/OS 3.2 ISPF | lspf |
|---|---|---|
| Platform | z/OS, 3270 | Linux only, ncurses in a terminal; C++ with Boost |
| Unicode | CCSID support | not mentioned |
| Calling interfaces | ISPLINK, ISPEXEC | ISPEXEC and C++ methods; no ISPLINK (Notes 1) |
| Rexx | TSO/E REXX | ooRexx only, optional (tested 4.2 and 5.1) |
| Split screen | split line, SPLIT and SPLITV | split screen, but no split line: each logical screen gets the whole screen (Notes 8) |
| Command line at bottom | option | not available (Notes 30) |
| Background work | batch jobs | applications run as threads; SUBMIT starts one in the background |
| Libraries | ISPPLIB, ISPMLIB ... | ZPLIB, ZMLIB ...; the ISP names work as aliases; directories on Linux (Notes 19) |

### Dialog services (ISPEXEC)

**Present:** ADDPOP, BROWSE, CONTROL, DEQ, DISPLAY, DSINFO, EDIT, EDREC, ENQ,
FTCLOSE, FTERASE, FTINCL, FTOPEN, GETMSG, LIBDEF, LIST, LMCLOSE, LMDDISP,
LMDFREE, LMDINIT, LMFREE, LMGET, LMINIT, LMMADD, LMMDEL, LMMFIND, LMMLIST,
LMMREP, LMOPEN, LMPUT, LMQUERY, LOG, PQUERY, QBASELIB, QLIBDEF, QTABOPEN,
QUERYENQ, REMPOP, SELECT, SETMSG, all the TB services, VERASE, VGET, VIEW, VPUT.
VDEFINE, VCOPY, VREPLACE, VDELETE and VRESET are C++ methods (in ISPF, too, they
are for programs, not Rexx).

**Not found:** BRIF, EDIF, VIIF, EDIREC, FILESTAT, FILEXFER, LMCOMP, LMCOPY,
LMERASE, LMHIER, LMMDISP, LMMOVE, LMMREN, LMMSTATS, LMDLIST, LMPRINT, LMRENAME,
VMASK through ISPEXEC, VSYM, and the graphics services. Its own doc says of
tables: "Not well tested."

### Panels

**Sections found:** )ABC, )ABCINIT, )ABCPROC, )AREA, )ATTR, )BODY, )END, )FIELD,
)HELP, )INIT, )MODEL, )PANEL, )PNTS, )PROC, )REINIT, plus its own )COMMENT.
**Not found:** )CCSID, )INEXIT, )LIST.

- lspf's own panel body is a list of FIELD, TEXT, TBMODEL ... statements. ISPF
  panels are converted by a Rexx program (panconv), with restrictions
  (Notes 2; doc/Panels).
- Only some CUA attribute types; AB and ABSL aren't (Notes 31). PANEXIT: REXX
  and LOAD only (Notes 34). `*REXX` in panels works, through ooRexx.
- DTL: there is a Rexx DTL converter (rexx/lspdtlc); its scope was not checked.
- Extras: INCLUDE in panels, ACTIONBAR ordering, field history (.HIST), field
  expansion with the Tab key.

### File tailoring

The parser names all 21 skeleton statements, but doc/fTailor and Notes 32 say:
built-in functions not implemented; )IF, )ELSE and )SETF not implemented; `?`
continuation not implemented; conditional )DEFAULT not supported. Whether the
documentation is behind the code isn't settled; it would take a test.

### Editor

**Primary commands from the ispf.md list not found:** AUTOLIST, MODEL, PACK,
RMACRO, SOURCE, SUBMIT, VERSION (none of the seven occurs anywhere in the
editor's source). SUBMIT may come from the Rexx program rexx/submit, which
was not read. The rest are there: CHANGE, FIND, EXCLUDE,
SORT, HILITE, COMPARE, UNDO, RECOVERY, PROFILE, DEFINE, IMACRO and so on.

**Line commands:** all of ISPF's except TE (text entry) were found, plus extras
of its own: T, TJ, TR, TX (text), W, SI, XI, MN.

**Macro commands:** the ISREDIT set, including CURSOR, DATA_CHANGED,
DATA_WIDTH, DATAID, DATASET, DISPLAY_COLS, LINE_AFTER, LINE_BEFORE, MASKLINE,
RANGE_CMD, SEEK, XSTATUS, and also RECFM and LRECL (behavior not checked).
Macros in ooRexx or C++, line command macros included.

### Utilities and options

| ISPF | lspf |
|---|---|
| 0 Settings | yes (option 0.0 named in the ChangeLog) |
| 3.1-3.3 Library, Data set, Move/Copy | no separate utilities found; LM services cover some |
| 3.4 Data set list | a file list application |
| 3.12-3.13 SuperC | a compare utility (pdiff), not SuperC's syntax |
| 3.14-3.15 Search-For | SRCHFOR, through grep |
| 6 Command | a command shell (pcmd0a) |
| 7 Dialog Test | small: display a panel and show system variables; "check/preprocess panels" marked "not yet implemented" |
| Other | its own system utilities, including systemd |

### Mainframe data

Not found: RECFM and LRECL for files (apart from the editor's macro
commands), member statistics, XMIT, AWS, WYLBUR, FDR, or archives.

## What it means for this project

- **Our plan goes beyond lspf** in file tailoring, the LM services, Dialog Test,
  SuperC and Search-For, 3270, the split line, Regina and NetRexx, Unicode,
  platforms, and every mainframe format.
- **lspf goes beyond our plan** in some details worth considering: tasks as
  threads, so a failing dialog doesn't take down its logical screen (Notes 16);
  field history and expansion; the INCLUDE statement in panels.
- **Its license forbids copying** its code into a program under the MIT license. Reading it for
  design and running it to compare behavior are fine.
