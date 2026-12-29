# The archive formats, and what each can keep

## 1. What this is

A library is a holder of named members. This project reads and writes several
kinds, and they are not equal: some record everything a partitioned data set's
directory entry holds, some record a name and the octets and nothing else.
This document says, format by format, what is kept and what is lost, and
**defines the mapping** for every format that can keep the ISPF statistics at
all.

It exists because a copy must be able to say what it will cost before it is
made (Shmuel, 28 December 2026: "some, e.g., iebcopy, can carry ispf
statistics, but others, e.g., directory, 7z, cannot. for those formats with A
support, define mappings"). The abstract class asks the question in a form a
program can act on, in `src/libraries.ads`:

    Statistics_Held       None | Native | By_Extension | Inherited
    Statistics_Of_Format  Absent | Kept | Narrowed | Derived, per field
    Statistics_Mapping    where each statistic goes, in words

`pdsutil --format <library>` prints all three.

The statistics themselves are the nine fields of `Members.Statistics`:
version, modification, created date, changed date, changed time, initial,
current and modified line counts, and the userid.

## 2. The formats

| Format | Where the members sit | Statistics | What else is lost |
|---|---|---|---|
| this project's library ([FORMAT.md](FORMAT.md)) | one byte stream, in clusters | **Native** | nothing |
| directory with an entry file (`Libraries.PDS`) | files of the file system | **By_Extension**: the entry file PDSDIR | nothing |
| directory with no entry file | files of the file system | **None** | statistics, record format and length, code page, numbering |
| IEBCOPY unload | one file, the original's own unload | **Native** | nothing of the directory; the host's code page needs converting |
| XMIT (TSO TRANSMIT) | one file, an unload inside control records | **Native** | as IEBCOPY |
| AWS tape image | blocks of whatever was dumped | **Inherited** | what the dumped thing loses |
| tar | one file, a header and the octets per member | **None** as tar writes it; **By_Extension** with a pax header | record format and length, code page |
| zip | one file, compressed entries | **None** as zip writes it; **By_Extension** with a field of ours | record format and length, code page |
| 7z | one file, compressed entries in a solid block | **None** | statistics, record format and length, code page, numbering |
| gz of an archive (`.tar.gz`, an unload) | one compressed stream | **Inherited** from the archive inside | what the inner format loses |
| gz of one member (`PARSER.gz`) | one compressed stream | **By_Extension**: a gz extra subfield (section 5.1) | record format and length, code page, unless the keywords carry them |
| bz2, xz, Z | one compressed stream | **Inherited**, or **None** for a single member | what the inner format loses; these three have no header field of their own |
| TERSE (`.trs`, TRSMAIN and AMATERSE) | one compressed data set, written on the original | **Native** where a PDS was tersed: its directory comes with it. **None** where a sequential data set was | nothing of a tersed PDS; the data set's own attributes survive either way (section 5.2) |
| ar | one file, members with a short header | **None** | as 7z, and the names are short |

Two notes on the table. A **directory** is two cases, not one: this project's
own kind, a directory whose files are the members, keeps every statistic in
the entry file PDSDIR among the
members, and a directory written by anything else carries none -- which is why
`Libraries.PDS` answers By_Extension rather than Native. And **tar and zip**
are each one case in the code today, None, because nothing yet reads or writes
the extension defined in section 3: the format could carry the statistics, the
program does not. That is stated as unbuilt rather than claimed.

## 3. The mapping for By_Extension formats: one vocabulary

Tar and zip both have room for data of a vendor's own. Rather than a scheme
per format, there is **one set of keywords**, written as `keyword=value` text,
and each format says only where that text sits:

| Keyword | Value | Statistic |
|---|---|---|
| `ZOSCLONES.level` | `1` | the level of this vocabulary, written first, so a reader knows what follows |
| `ZOSCLONES.version` | decimal | version number |
| `ZOSCLONES.modification` | decimal | modification number |
| `ZOSCLONES.created` | `YYYY-MM-DD` | created date |
| `ZOSCLONES.changed` | `YYYY-MM-DDThh:mm:ss` | changed date and time, one keyword for both |
| `ZOSCLONES.lines.initial` | decimal, no halfword limit | initial line count |
| `ZOSCLONES.lines.current` | decimal, no halfword limit | current line count |
| `ZOSCLONES.lines.modified` | decimal, no halfword limit | modified line count |
| `ZOSCLONES.userid` | up to 8 characters | userid |
| `ZOSCLONES.recfm` | `F`, `V`, `U` | record format: not a statistic, but lost with them |
| `ZOSCLONES.lrecl` | decimal | record length |
| `ZOSCLONES.codepage` | a code page name the service knows | the member's code page |
| `ZOSCLONES.numbering` | `none`, `std`, `cob`, `std+cob`, `wylbur` | the numbering the member carries |

Values are UTF-8. A keyword that is absent means the statistic is unknown,
which is not the same as zero; a reader ignores keywords it does not know; a
writer never invents a value to fill a keyword.

**Where the text sits:**

- **tar**: a pax extended header (type `x`) before the member's own header, in
  pax's own `length key=value\n` form, so that every pax-aware tar reads and
  copies it and no other tar is disturbed by it. The dates stay in the
  keywords above rather than in pax's `mtime`, because `mtime` is the file's
  modification time and the ISPF changed date is not that.
- **zip**: the entry's own comment, as lines of `keyword=value`. The comment
  is proposed over an extra field because an extra field needs a header id
  assigned by the format's keeper, and an unregistered id collides silently,
  whereas a comment is defined to be text and is visible to anyone listing the
  archive. **[proposed]**

## 4. The mapping for Native formats

### 4.1 This project's own library format

**The layout is not restated here.** The directory entry's fields are
specified once, in [FORMAT.md](FORMAT.md) section 3, as tagged fields -- a
two-octet tag, a two-octet length, the value -- and the statistics are the
tags X'20' to X'2F' in that table. This section would otherwise be a second
specification of the same octets, which is how two documents come to disagree.

What belongs here is the mapping from the program's statistics to those tags:

| `Members.Statistics` | Tag |
|---|---|
| version | X'20' |
| modification | X'21' |
| created | X'22' |
| changed, date and time together | X'23' |
| current line count | X'24' |
| initial line count | X'25' |
| modified line count | X'26' |
| userid | X'27' |
| -- | X'2F', user data that came with the member and is not ISPF's, kept as found |

Two properties of that layout matter to the statistics and are therefore
repeated, not invented:

- **A line count is four octets, not a halfword.** The original's halfword was
  the original's limit, not a property of a line count, and nothing of ours
  narrows to it (Shmuel, 28 December 2026: "no need to preserve the tiny user
  HW coun of real PDS, except for mainframe formats, e.g., iebcopy, xmit").
  This format, the entry file PDSDIR and the keyword vocabulary of section 3
  all hold a count as wide as `Members.Count`; only IEBCOPY and XMIT keep the
  narrow field, because there the layout is not ours to widen and being read
  by the original is the whole point.
- **An absent tag means "not recorded"**, never zero, so nothing extra is
  needed to tell the two apart, and a statistic nobody recorded cannot be
  written.

### 4.2 IEBCOPY unload, and XMIT

An unload carries the data set's own directory entries, and the ISPF
statistics sit in a directory entry's **user data**, which is where ISPF put
them and where ISPF reads them. A member's entry in an unload therefore needs
no mapping of ours: it needs the original's layout, read and written as it
stands. The fields line up one for one --

| Ours | Theirs |
|---|---|
| version, modification | the version and modification level in the user data |
| created, changed | the creation and last-change dates, and the change time |
| initial, current, modified lines | the three line counts |
| userid | the userid, in the host's code page |

-- with three things to settle before any code is written:

1. the user data is in the host's code page, so the userid is converted
   through the code page service and never copied octet for octet;
2. the original's line counts are **halfwords**, so a member with more lines
   than a halfword holds already had a wrong count on the original. Read it as
   it stands and say so; never silently widen it;
3. the exact offsets, the packing of the dates and the width of each field are
   **not written here from memory**. They are to be taken from *z/OS ISPF
   Services Guide* and *z/OS DFSMSdfp Utilities* (FORM codes to be filled in
   from the editions used), and this section is **unverified until then**, per
   framework.md section 8.2: a document that has not been read is named, not
   quoted.

XMIT wraps an unload in control records, so its mapping is 4.2 and nothing
more: what remains to be written is the unwrapping, not another statistics
layout.

## 5. Inherited, and the compressed stream

A tape image holds blocks of whatever was dumped to it; a compressed stream
holds one archive of another format. Neither records a statistic of its own
and neither loses one: the answer is whatever is inside. A holder of this kind
reports `Inherited` and, asked for the mapping, gives the mapping of the
format it found inside. `MYLIB.tar.gz` therefore keeps exactly what the tar
keeps, and an unload that was compressed keeps its own directory entries
whole.

### 5.1 gz is not only a wrapper

`Inherited` is the whole answer for bz2, xz and Z, which carry nothing but the
compressed octets and a little framing. It is **not** the whole answer for gz,
and the first draft of this document was wrong to say so.

A gzip stream has a header with optional fields of its own: the original file
name, a comment, and extra subfields, each with a two-octet id, which is a
place made for exactly this -- data belonging to whoever wrote the stream.
So:

- **`PARSER.gz`**, a single member compressed, is a container of exactly one
  member, and that member's **name comes from the header's original-name
  field** where there is one, rather than from the file name with the suffix
  struck off. A file renamed in transit therefore still gives the member its
  own name.
- **The statistics go in an extra subfield**, in the keyword vocabulary of
  section 3, under an id of this project's own. **[proposed]**
- **Not in the comment field**, although a comment is the obvious place: the
  comment is defined as Latin-1 text, so a value this project may hold --
  a userid in Hebrew, a code page name outside Latin-1 -- could not go in it
  faithfully, and writing it mangled would be a silent loss of the kind this
  project does not commit. An extra subfield carries octets and is safe for
  UTF-8.
- **The stream's modification time is the file's, not the ISPF changed
  date**, and the two are not conflated: the keyword is read for the
  statistic, the gz time for nothing, as with zip.
- Where a gz holds an archive rather than one member, all of this is beside
  the point and the answer is `Inherited`.

The field names, the flag bits that say which optional fields are present, and
the subfield layout are **to be verified against RFC 1952** before code is
written; this section is marked unverified until then, by the same rule as
section 4.2.

### 5.2 TERSE packs a data set, and a PDS is a data set

TERSE -- TRSMAIN, and AMATERSE after it -- packs a data set for transfer,
typically by FTP, and unpacks it at the other end. The first draft of this
section called it a wrapper around an XMIT and was wrong twice over, as Shmuel
pointed out on 28 December 2026 ("When did they start tersing XMIT? Doesn't
AMATERSE have PDS support?"). Checked against the manual rather than argued:

**AMATERSE packs a partitioned data set directly.** The z/OS 3.1
documentation lists what it supports -- sequential data sets, which VM TERSE
can unpack; partitioned data sets, and PDSEs that hold no program objects;
large format data sets; fixed and variable, blocked and unblocked, spanned and
unspanned records; and records carrying printer control characters.

So TERSE is **not only a wrapper**, and it is the one archive format here
besides the unload that was built to carry a library:

- **A tersed PDS is a library.** Its directory is packed with it, so the ISPF
  statistics come across as the original kept them, which is `Native` -- the
  mapping is the original's own, as section 4.2 describes for an unload, and
  not a scheme of ours. Statistics are lost only to the extent the original
  had already lost them.
- **A tersed sequential data set is one member**, because there is no
  directory in it to hold anything: `None` for statistics, and the member
  named by the data set.
- **Either way the data set's attributes survive** -- record format, record
  length, block size -- because a terse was written to restore a data set, not
  merely a file. That is what sets it apart from gz, where the same data would
  arrive knowing neither its format nor its length, and it comes through the
  ordinary member attributes rather than the statistics.
- **A PDSE holding program objects is out of scope**, by the manual's own
  list, and is refused by name rather than half read.

**Nothing here claims that an XMIT is usually tersed.** An XMIT file is itself
a sequential data set, so a terse of one is possible and would nest -- terse,
then XMIT, then the unload inside it -- and the classes compose if it turns up.
But the usual forms are the two the manual describes: a data set tersed
directly, or a data set transmitted. No source was found for the chain the
first draft asserted, and the assertion is withdrawn.

Two methods still have to be told apart (TRSMAIN's and AMATERSE's PACK and
SPACK), and a stream whose method this build cannot decompress is refused with
the method named, never read as though it were the other.

Source: *z/OS MVS Diagnosis: Tools and Service Aids*, "AMATERSE: Pack and
unpack a data set", z/OS 3.1 edition, read 28 December 2026
(<https://www.ibm.com/docs/en/zos/3.1.0?topic=aids-amaterse-pack-unpack-data-set>);
the FORM code of the 2.4 edition is GA32-0905-40 and the 3.1 edition's was not
confirmed. The supported data set kinds above are from that page. The header
layout, the method flags and the attribute fields are **not** on it and remain
to be found before code is written.

Whatever is inside, there is no reading one member out of the middle of a
compressed stream: it is decompressed from its start, so listing a compressed
archive costs the whole file. The class says so rather than letting a caller
find out by waiting.

## 5.3 Writing an archive, and what it costs

Reading is not the whole of a format's contract: whether a member can be put
in, changed or taken out belongs to the format too, and the formats differ
(Shmuel, 28 December 2026: "zip supports adding/replacing members, at the
expense of space").

| Format | Add a member | Replace a member | What it costs |
|---|---|---|---|
| this project's library | yes | yes | a cluster at a time, accounted for |
| directory | yes | yes | the file system's own |
| zip | append the local header and data, rewrite the central directory | the same, the directory pointing at the new copy | the old copy's octets stay in the file as dead space |
| tar | append a header and the data at the end | append, the later copy winning in most readers | the old copy's octets stay in the file |
| 7z, bz2, xz, Z | no (the archive is one compressed stream) | no | -- |
| gz (one member) | rewrite the stream | rewrite the stream | the whole file is written again |
| IEBCOPY unload, XMIT, AWS | yes in principle, by appending | the same | dead space, as on the original |
| TERSE | no (the packed data set is one object) | no | -- |

The dead space a zip or a tar accumulates **is the waste a PDS accounts for**,
under another name, and the remedy is the same one: rewrite the archive
without the dead entries, which is what a compress is. A format that comes to
be written here therefore gains two things at once -- the write operations and
a waste figure in the space it reports -- and `--compress` means for it what it
means for a library.

None of these is implemented yet: every archive this project has met so far
arrived as somebody else's file. `Libraries.Filed` answers `Writable` False as
a **default** for a format whose writing is not written, and its refusal says
that it is this program that cannot yet, not that the format forbids it.

## 6. What a program does with the answer

- **Reading**: nothing changes. A member from a format with no statistics has
  `Has_Stats` false, as it always has; no value is invented.
- **Writing**: a copy into a format that cannot keep what the source has warns
  and names the fields, which `Statistics_Of_Format` gives it field by field,
  and the caller decides. A utility told to preserve the statistics and unable
  to refuses, rather than writing half of them.
- **Round trip**: a copy out and back into this project's own format keeps
  everything only where the format in the middle was Native or By_Extension.
  Through 7z, ar or a plain tar the statistics are gone for good, and the copy
  says so before it starts rather than after.

## 7. Open questions

- Whether the zip mapping should use the entry comment (section 3) or ask the
  format's keeper for an extra field id. The comment is proposed.
- Whether a `Derived` line count -- counted from the member's records where
  the format kept none -- should be offered at all, or whether an unknown
  count should stay unknown. The fidelity type carries the case either way,
  since a format may keep some fields and derive others.
- Whether writing the pax header should be optional, since it makes an archive
  that an old tar lists with an extra entry per member.
- Which two-octet id the gz extra subfield should use, and whether to look for
  a convention before choosing one (section 5.1).

## 8. Who decided what

The requirement, the formats to cover and the distinction between those that
can carry the statistics and those that cannot are Shmuel's (28 December 2026,
quoted in section 1). The vocabulary of section 3, the layout of section 4.1
and everything marked `[proposed]` are Claude's (Opus 5) draft, to be
confirmed or replaced. Section 4.2 is unverified until the manuals it names
are read.
