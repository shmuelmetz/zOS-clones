# tests/pds -- the simulated partitioned data set

`t-library.rex` drives the `Libraries` package through `pdsutil`, built by
`make pds`. A test that needs the build says so and is skipped with a
message, never silently.

What it holds the package to, from framework.md section 4.1:

- a directory with no entry file is a library, and its files are members;
- a member with no statistics is not an error, and its fields read *unknown*,
  never zero;
- statistics written through `--set` survive a rewrite of the entry file, and
  a field never set stays unknown;
- members are matched caselessly, and the spelling the library holds is the
  one reported, not the one typed;
- a code page is marked *recorded* or *default*, so a later correction knows
  which it is correcting;
- a member that is not there, and an entry file that cannot be understood,
  fail with a message naming the member, or the line number and the text that
  was wrong.

`t-sources.rex` drives the abstract class and its concrete kinds: a
directory library, a tar archive built by `tar` itself, a plain file as a
source of one member, and a concatenation of all three. It holds them to:

- each kind naming itself and saying what its format cannot hold -- nothing
  for a directory library, statistics and code pages for a tar, more than one
  member for a file;
- a concatenation taking parts of different kinds, in search order;
- the first part holding a name winning, as on z/OS, with that name listed
  once;
- what the concatenation cannot hold being the union of its parts', named
  part by part, and the library contributing nothing to it.

It is skipped with a message where `tar` cannot be reached. GNU tar reads
`C:\...` as a remote host, so the archive is built from relative names with
the current directory moved.

`t-kinds.rex` drives the four kinds of source and what they differ in,
numbering: an unsequenced stream with no numbers; a sequenced stream whose
number comes out of columns 73 to 80, and out of the text, with a short
record left unnumbered rather than numbered zero; the same file read
unsequenced, where the field is data; a COBOL-style field in columns 1 to 6;
and a WYLBUR stream in both of the format's number forms, whole numbers and
fractional, with the blank runs restored and the text left in EBCDIC.

The WYLBUR blocks are built by the tools repository's own encoder
(`repos\tools\src\wylbur.cls`), through [wylfixture.cls](wylfixture.cls), so
the Ada decoder and that encoder are held to each other rather than to one
reading of the format. The fixture converts its text to EBCDIC from
`codepage/tables/037.tbl`, which is data rather than code under test. Those
cases are skipped with a message where that encoder is not on the machine; the
directory comes from the `TOOLS_SRC` environment variable, and otherwise from
the tools repository beside this one.

Until 28 December 2026 the fixture ran `wylbur.py`, the encoder's parallel in
the same repository, and the suite needed a Python interpreter for these
cases. It does not now: ooRexx runs the whole suite.

`t-numbering.rex` drives the requirement that the simulated PDS support
ISPF and WYLBUR numbering: the entry field that records which a member
carries, and an older entry file without it still loading; ISPF STD in the
last eight columns of a fixed-length record and the first eight of a
variable-length one; COBOL numbering in columns 1 to 6; both fields at once,
with the standard one taken by default and the COBOL one on asking; WYLBUR
numbering read as a WYLBUR stream with no columns involved; a member said to
be STD numbered with no record format refused, with the member still
showable; and text read as a sequence field refused rather than taken as a
number.

`t-library-properties.rex` drives the rest of the original simulated-PDS todo
of 25 December 2026: what a member may be called (Unicode letters and digits,
`#`, `$`, `@`, `_`, with a name refused by the character and its position);
what the library itself carries, as against what a member carries -- a default
record length and how many generations it keeps, recorded in the entry file's
header and read back as `unset` where nothing was recorded; the member
statistics the library keeps; and the distinction his correction of 28 December
turns on, that a physical line number is derived and always there while a
sequence number is recorded and is absent when nothing recorded it.

`t-space.rex` drives the member-level operations and the space: a member added
takes whole blocks; adding a name the library holds is refused; a member
deleted gives the entry back but leaves its space wasted, and a compress
reclaims it; a member that will not fit is refused with what is needed, what is
free, what is wasted and whether a compress would make room, leaving the
library as it was; a member replaced leaves its old space behind under a
partitioned data set's rules and reuses it at once under a PDSE's; the
directory is counted in octets; and a library that states no block size and
allocation has no space simulated and refuses nothing.

`t-generations.rex` drives the number of generations as part of the library's
definition: a library whose definition says nothing keeps the current copy
alone; told to keep three, it keeps two behind the current one for every
member, the oldest rolling off past that; a generation past the definition is
refused with the count; recovery makes a generation current and puts what was
current into generation 1; a generation file is neither a member nor a bad
name; deleting a member takes its generations with it; and a generation, being
a copy, is counted in the library's used space.

`t-library-properties.rex` also drives the PDS's use of the shared record I/O
service: a member read as the records its entry describes, in the code page
its entry records, and a member with no record format recorded told what is
missing rather than read wrongly.
