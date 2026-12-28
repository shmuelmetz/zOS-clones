# The library format: one byte stream

WHAT THIS IS. The on-disk format of a simulated partitioned data set. It is
what Shmuel's original requirement of 24 December 2026 asked for -- "design a
library format", with space reuse and a structure for deleting, inserting and
replacing -- in the structure he spelled out on 28 December when the code had
gone another way (pds/REQUIREMENTS.md, "What a library is: its structure"). A library is one byte stream in a file system. The file
system holds an entry for the library and for nothing in it: no member has an
entry of its own, and the library's own directory, inside the stream, is what
names the members.

This document is the specification. It is written to be implementable without
further decisions, and every place where it decides something Shmuel did not
state is marked **[proposed]**, so that he can overrule it before code is
written against it.

Nothing here is built yet. What `Libraries.PDS` does today -- keep each
member as a file of the file system -- is not this format and does not
implement the requirement; see pds/REQUIREMENTS.md.

## 1. The regions of the stream

Three regions, in this order, as he listed them:

| # | Region | What it holds |
|---|--------|---------------|
| 1 | metadata | what belongs to the library as a whole: the code page, the default record format and length, the generation count, the allocation unit, the architectural level |
| 2 | library directory | one entry per member: name, pointer, user data, attributes |
| 3 | remaining clusters | the members themselves, and the free space among them |

The cluster is the unit of allocation inside the stream, and the unit every
figure in region 1 and every pointer in region 2 is counted in. It is the
library's own: fixed when the library is created, recorded in region 1, and
unchanged by copying the library to another volume (the ruling of
28 December 2026).

Only the first of the three is at a fixed place. **[proposed]** The metadata
occupies cluster 0, and cluster 1 is the journal header that makes a change
to the library whole or absent (section 6). Everything after them --
directory clusters and member clusters alike -- is allocated from the free
cluster list, so there are no region boundaries to move and no reserved area
to run out of. A pointer is a cluster number, never an octet offset.

### 1.1 Conventions **[proposed]**

- **Numbers** in the clusters are unsigned, big-endian and unaligned, so a
  dump reads as the number does. The metadata alone is text (section 2).
- **A cluster number** and a count of clusters are 4 octets. Cluster 0 is the
  metadata, which nothing points at, so a pointer of 0 means "none". The
  largest library is 2^32 clusters: 16 TiB at 4096 octets.
- **An extent** is 8 octets: the first cluster, then the count, which is
  never 0.
- **The cluster size** is the cluster of the volume the library is created
  on. Where that is under 4096 octets, it is the smallest whole number of the
  volume's clusters that makes 4096, because an entry has to fit four times
  into a directory cluster (section 3). It is a power of two, 4096 octets to
  32 MiB.
- **Reserved** fields are written as 0. A nonzero one is reported by the
  check of section 7 and otherwise ignored.

### 1.2 The cluster header **[proposed]**

Every cluster except the metadata and the members' data begins with the same
32 octets:

| Offset | Length | Field |
|---|---|---|
| 0 | 4 | what the cluster is, in ASCII: `PDSL` directory leaf, `PDSX` directory index, `PDSM` extent map, `PDSQ` sequence map, `PDSF` free list, `PDSJ` journal header |
| 4 | 2 | architectural level of this structure: 1 |
| 6 | 2 | reserved |
| 8 | 4 | this cluster's own number, so that a cluster written in the wrong place is recognized |
| 12 | 4 | CRC-32C of the whole cluster, computed with this field 0 |
| 16 | 4 | number of items |
| 20 | 4 | previous cluster of the same chain, or 0 |
| 24 | 4 | next cluster of the same chain, or 0 |
| 28 | 4 | in a leaf or index, the offset of the lowest octet in use by an item; otherwise 0 |

A member's data clusters have no header and no check value: they hold the
member's octets and nothing else, so that a member in one extent is read with
one read. What describes them is in the entry.

## 2. Region 1: the metadata

One cluster, holding:

- the format name and the **architectural level**, as the first field, so
  that a reader refuses a level it does not know rather than misreading what
  follows (the standing rule: every visible major data structure states its
  level);
- the cluster size in octets, the one figure that cannot be deduced from
  anything else in the stream;
- the number of clusters the library has, and the number of the directory's
  root cluster, which is an entry cluster until the first split makes it an
  index;
- the code page the members' octets are in, by name, for the shared code page
  service;
- the default record format and length, which a member may override;
- the generation count;
- the free-space anchor (section 5).

**[proposed]** The region is text, in the project's own `keyword=value` form,
one field to a line: a user can read it with any tool that shows the start of
a file, and the cost over a packed header is nothing, since the region is one
cluster either way. It is **not** to be changed with a text editor: one octet
more or less moves every cluster after it. Changing a field is the utility's
work.

The text is UTF-8, each line ends with LF (X'0A'), and the octets after the
line `end` are X'00'. The first two lines are fixed; the others may come in
any order.

| Line | Meaning | If absent |
|---|---|---|
| `zosclones-library 1` | the format's name and the library's architectural level. Always first | not a library |
| `cluster=4096` | cluster size in octets. Always second | malformed |
| `clusters=n` | clusters in the stream that the library accounts for | malformed |
| `root=n` | the directory's root cluster | malformed |
| `change=n` | count of committed changes, 1 at creation (section 6.3) | malformed |
| `allocated=n` | the most clusters the library may have; replacing a member may raise it (section 4) | no limit but the file system's |
| `codepage=name` | code page of the members' octets | not known; a member must state its own |
| `recfm=f`, `v` or `u` | default record format | none stated |
| `lrecl=n` | default record length | none stated |
| `maxgens=n` | generations to keep, the current one included | the current one only |
| `free=first,count` | one free extent; at most 64 such lines | no free extent held here |
| `freemore=n` | first `PDSF` cluster (section 5) | no more free extents |
| `end` | last line | malformed |

The first two lines never change after the library is created and lie in the
first 512 octets, so a rewrite of cluster 0 that is cut short by a crash
still leaves the cluster size readable, and with it the journal header.
Sixty-four `free` lines take at most 1728 octets, which leaves the smallest
cluster more than half empty for the rest.

A keyword a program does not know is kept when it rewrites the region, and
reported by the check. Anything that an older program could damage by not
knowing it is not added as a keyword: it **raises the level**, and a program
refuses a level higher than it knows, naming both.

## 3. Region 2: the library directory

One entry per member, each holding exactly what he listed:

1. **name** -- any Unicode alphanumeric, `#`, `$`, `@`, `_` (`Member_Names`),
   in UTF-8;
2. **pointer** -- where the member's clusters are: a list of extents, each a
   first cluster and a count, since a member may be split (section 4). The
   entry holds the first few extents itself and, where a member needs more,
   the number of a map cluster holding the rest, taken from the free list
   like any other cluster. Deleting the member returns every extent to the
   free list;
3. **user data** -- what ISPF keeps: created, changed, version, lines, the
   user who changed it. **[proposed]** A member brought in from a real data
   set may carry user data that are not ISPF's, such as a load module's;
   those are kept as found (tag X'2F' in 3.2), never dropped;
4. **attributes** -- record format and length, the numbering (kind and where
   in the record), the code page where it differs from the library's, and the
   octet length of the member's data, which the cluster count cannot give.

**The directory is expandable** (Shmuel, 28 December 2026): when a directory
cluster is full, another is taken from the free cluster list, so the only
limit on the number of members is the space in the library. The
original's fixed directory, and its "directory full" condition, are not
reproduced: nothing here has to be decided when the library is created.

### How the directory is found and kept in order

What the access is, first. These are the accesses that reach **this**
directory, which is not the same as the accesses a user makes: a concatenation
sits above the containers and asks each part in turn through the container
interface, and a part may be a tar or a zip whose lookup has nothing to do
with this format (concatenations.ads, framework.md 4.1). What arrives here is
one library's own lookup and its own listing.

- a library is opened and then asked for many names: the editor's member
  list, a copy of everything, a build reading what it needs;
- **a lookup that finds nothing is as common as one that succeeds**, because
  a concatenation asks each part in order and every part but one answers no.
  A miss must therefore cost what a hit costs, which is what rules out any
  arrangement that searches until it is satisfied: a chain pays the whole
  directory for every no;
- a member's statistics change on every save, which rewrites one entry and
  must move nothing else;
- members are added and deleted far less often than they are read, but a
  library is built one member at a time, so adding must not cost the whole
  directory;
- the names are wanted in order, for every member list there is.

A **linear search** answers none of this well, and that is the familiar
answer to avoid (Shmuel, 28 December 2026): a chain of clusters read until
the name is found, or one sorted stream read whole and rewritten from the
insertion point on. The first gives up the order and reads everything; the
second rewrites every cluster after the insertion -- 132 KiB for a
thousand-member directory on each new member, when one cluster should have
sufficed.

So the directory is **paged and ordered, and the pages split and merge**
(Shmuel, 28 December 2026: "the splitting and merging seem necessary"):

- entries live in clusters, in name order within a cluster;
- a cluster that overflows **splits**: a new cluster comes from the free
  list, half the entries move to it, and the separating name goes to the
  level above. An insertion therefore writes one cluster, or two and an index
  cluster when it splits, and never the whole directory;
- a cluster that falls empty, or that can be joined with its neighbour,
  **merges**, and the freed cluster goes back to the free list. That is the
  space reuse of the requirement, applied to the directory itself;
- above the entry clusters is an index of separating names and the clusters
  below them, one level while a level holds, another when it does not. The
  metadata names the root.

That is the B-tree category, which is the obvious one for an ordered, paged,
growing directory; which member of it, and why, is the next section. It is
here because the access asks for exactly what such a structure does, a cheap
no among the rest: a lookup
reads one cluster per level, two or three for any library this will see
(3.3); a listing walks the entry clusters in order, no sorting
anywhere; a statistics rewrite touches the single cluster holding the entry;
and growth and shrinkage are a cluster at a time, from and to the free list.

**The same evolution happened on the mainframe** (Shmuel, 28 December 2026):
"there was a parallel evolution in mvs, when pdse replaced pds and its linear
directory". So the choice here is not a departure from the original but the
one the original itself made, and for the same reason -- a directory searched
from one end does not survive the number of members people keep in it. What
this project calls a simulated partitioned data set is, in its directory, the
later of the two.

The alternatives, with what each costs here:

| Arrangement | A lookup | Add a member | Names in order |
|---|---|---|---|
| chain of clusters, searched | every cluster until found, and the whole directory for a name that is absent | one cluster, appended | not kept |
| one sorted stream, read whole | in memory, after reading it all | every cluster after the insertion | kept |
| **ordered pages that split and merge** | one cluster per level | one cluster, or two and an index on a split | kept |
| hash of the name to a cluster | one cluster, usually | one cluster, until it rehashes | not kept |

### Which of the B-trees

"B-tree" is a category, not a design: the family has several members, and
they differ in what they cost here (Shmuel, 28 December 2026). An entry in
this directory is large -- name, extents, user data, attributes, perhaps 128
octets -- and a cluster is 4096, so roughly thirty entries to a cluster. A
separating name is a few dozen octets, so an index cluster holds hundreds of
them. That ratio decides most of what follows.

| Variant | What it does differently | Here |
|---|---|---|
| B-tree proper | entries in interior nodes as well as leaves | **no**: an interior cluster would hold thirty entries instead of hundreds of separators, so the tree is deeper and a listing has to visit interior clusters in the middle of the scan |
| B+-tree | entries only in the leaves; interior clusters hold separators and pointers | **yes**: the fanout above is a hundredfold, and the leaves are the whole directory, in order |
| B*-tree | before splitting, entries are redistributed into a sibling; a split makes three clusters out of two | **yes**, taken with the B+: it holds clusters about two-thirds full instead of half, which is space in the library the user paid for, and the cost is one more cluster written on an insertion that would have split |
| prefix B+-tree | a separator is shortened to the shortest string that still separates | **yes**, and it is nearly free: member names share prefixes (`PARSE1`, `PARSE2`, ...), and a shorter separator means more of them in an index cluster |
| B-link tree | each node points at its right neighbour, so a reader need not lock the path above it | **no**: it buys readers who walk the tree while a writer changes it, and here reading is serialized against writing (6.3). The neighbour pointer is in the leaves anyway (below), so the road is open |

**[proposed]** So: a **prefix B+-tree with B\* redistribution** -- entries in
the leaves only, separators shortened, and a full leaf redistributed into its
sibling before it is allowed to split. A library small enough that the whole
directory is one cluster has no index level at all: the metadata names that
cluster, and the first split is what creates the index.

The leaves are linked to their neighbours as well as reached through the
index, so that a listing is one pass without returning to the index between
clusters.

What that costs: redistribution means an insertion can write two leaves and
an index cluster where a plain B+ would write one leaf, and the shortened
separators mean the index cluster is rewritten when a shortened separator
stops separating. Both are paid on insertion, which is the rare operation
here, and bought with clusters saved and a shallower tree, which are paid for
on every read.

### 3.1 The key: how names are compared and ordered **[proposed]**

A name is kept as the user gave it and matched without regard to case
(framework.md 4.1). The tree therefore orders **keys**, not names:

1. the name with each code point replaced by its simple case folding
   (statuses C and S of Unicode's CaseFolding.txt; never the Turkic
   mappings), in UTF-8. Simple folding maps one code point to one, so a match
   never equates names of different lengths, as full folding would equate
   `STRASSE` and `Straße`;
2. X'00', which no name can hold, so that `ABC` sorts before `ABCD`;
3. 4 octets for the generation: 0 for the current copy, and 2^32 - *n* for the
   kept copy numbered *n*, so that the current copy comes first and the kept
   ones follow, newest first.

Keys are compared octet by octet, which for UTF-8 is code point order.
**A member list is in code point order** (Shmuel, 28 December 2026: "Code
point order"), so it is the leaves as they stand, with no sorting. On z/OS the
order is EBCDIC's, letters before digits; here digits come first.
**[proposed]** A list may be sorted in EBCDIC order on request. Nothing
is normalized (framework.md 3). Two members with equal foldings are the same
member, and adding the second is refused, naming both spellings.

**The order must not depend on the reader's Unicode tables.** Unicode promises
stable caseless matching only for strings normalized to NFKC, with full
folding ([Character Encoding Stability
Policies](https://www.unicode.org/policies/stability_policy.html), "Case
Folding Stability"), and a member name need be neither. So an entry whose
name has any character outside ASCII records its folded name (tag X'03'), and
the order is computed from what was recorded. An ASCII name records none: its
folding is A-Z to a-z, and no later table can change that.

### 3.2 A leaf **[proposed]**

After the header, a `PDSL` cluster holds one 4-octet slot per entry, in key
order, giving the entry's offset in the cluster. The entries themselves are
packed from the end of the cluster downward, in any order; the header's last
field says where they begin. Inserting an entry moves slots, not entries. The
gap between slots and entries is the free room; where the room exists but is
scattered, the cluster is repacked in memory before it is written.

The leaves are chained through the header in key order.

An entry is **variable in length**, and says only what is known:

| Offset | Length | Field |
|---|---|---|
| 0 | 2 | length of the entry, these two octets included |
| 2 | 4 | generation: 0 for the current copy, else the kept copy's number |
| 6 | 2 | length of the name in octets, 1 to 255 |
| 8 | *n* | the name, UTF-8, as the user gave it |
| 8+*n* | | fields, each a 2-octet tag, a 2-octet length and the value, in ascending order of tag, no tag twice |

| Tag | Length | Value |
|---|---|---|
| | | **where the member is** |
| X'01' | 8 to 64 | up to 8 extents, in the order of the member's data |
| X'02' | 8 | octets of data |
| X'03' | varies | folded name, where the name is not all ASCII |
| X'04' | 4 | first `PDSM` cluster, where there are more than 8 extents |
| | | **attributes** |
| X'10' | 1 | record format: 1 fixed, 2 variable, 3 undefined |
| X'11' | 4 | record length |
| X'12' | 1 | numbering: 1 `std`, 2 `cob`, 3 `stdcob`, 4 `wylbur` |
| X'13' | varies | code page, by name |
| X'14' | varies | code page that was assumed because none was stated; never together with X'13' |
| X'15' | 4 | block size the member came with: recorded, never acted on |
| | | **user data: ISPF's statistics** |
| X'20' | 2 | version |
| X'21' | 2 | modification level |
| X'22' | 9 | created |
| X'23' | 9 | last changed |
| X'24' | 4 | current lines |
| X'25' | 4 | initial lines |
| X'26' | 4 | modified lines |
| X'27' | varies | the user who changed it, UTF-8 |
| X'2F' | 1 to 62 | user data brought in with the member that is not ISPF's statistics, as found |
| | | **generations and aliases** |
| X'30' | 4 | on the current copy: the number it will have when it is replaced |
| X'31' | varies | on an alias: the name of the member it stands for. An alias has no extents |
| | | **sequence numbers** (section 4.2) |
| X'40' | 16 | lowest and highest sequence number in the member, 8 octets each, in thousandths |
| X'41' | 4 | first `PDSQ` cluster |

**An absent field means "not recorded"**, never zero and never a default the
reader may supply: a member with no X'12' has no numbering, one with no X'11'
takes the library's record length and, failing that, has none. This is the
rule of pds/REQUIREMENTS.md, "What is not magic", carried by the layout: there
is no way to write a value that nobody recorded. A tag a program does not know
is kept when the entry is rewritten.

A **date** is 9 octets: year (2), month, day, hour, minute, second (1 each),
and the offset from UTC in minutes (2, signed two's complement). The time is
the civil time that was recorded. A second of X'FF' and an offset of X'8000'
mean "not recorded", which is how statistics brought from elsewhere arrive.

**An entry is at most a quarter of the cluster less its header** -- 1016
octets of a 4096-octet cluster -- so that a split always has something to
divide. An entry that would be longer is refused, naming the member and both
lengths. In practice the name is what can be long; everything else here comes
to under 400 octets.

A member `ALPHA`, fixed 80, ten records, in cluster 7, no statistics, 50
octets:

```
00 32                             entry length 50
00 00 00 00                       generation 0: the current copy
00 05  41 4C 50 48 41             name, 5 octets: ALPHA
00 01  00 08  00 00 00 07  00 00 00 01        extent: cluster 7, 1 cluster
00 02  00 08  00 00 00 00 00 00 03 20         800 octets
00 10  00 01  01                              fixed
00 11  00 04  00 00 00 50                     record length 80
```

**Why not fixed-length entries**, as this section first proposed:

| | Fixed, 128 octets | Variable, tagged |
|---|---|---|
| typical member, 8-character name, full statistics | 128 octets | 125 octets and a 4-octet slot: 31 to a 4096-octet cluster |
| member with no statistics | 128 octets | about 55 |
| long name | a continuation entry, which a split must not part from its first half | a longer entry |
| "not recorded" | a flag beside every field, or a reserved value | the field is absent |
| a new attribute later | the level rises | a new tag |
| rewriting statistics | the one cluster | the one cluster, or a split where the entry grew and the leaf was full |

Only the last line favours the fixed form, and only when an entry grows.

### 3.3 An index cluster **[proposed]**

A `PDSX` cluster is laid out as a leaf is, slots then items. An item is the
child's cluster number (4 octets), the length of the separator (2) and the
separator. The first item's separator is empty. A child holds the keys from
its own separator up to, but not including, the next item's.

A separator is the shortest leading part of the right-hand child's lowest key
that is still higher than the left-hand child's highest key. It is cut at an
octet, not a character: it is compared, never shown. With separators of 8
octets an index cluster of 4096 holds about 225 children, so two levels carry
some 4,500 entries with the index full and the leaves two-thirds full, and
three carry some 460,000 with every level two-thirds full.

Index clusters are not chained; they are always reached from the root. How
many levels there are is not recorded, because the walk ends at the first
`PDSL`.

### 3.4 Splitting and merging **[proposed]**

Fullness is measured in octets, not in items.

- **Insertion** into a leaf without room first moves entries to the next leaf
  under the same parent, or else to the previous one. Only when both are full
  too are two leaves made into three, each about two-thirds full. A root leaf
  has no neighbour and splits in two, which is what creates the index.
- **Deletion** merges a leaf with a neighbour under the same parent when the
  two together would fill no more than two-thirds of one cluster. The third
  left over is what keeps the next insertion from splitting it again. An empty
  leaf is always freed, unless it is the root.
- **Index clusters** follow the same two rules. An index left with one child
  is freed and the child takes its place.

Merging at half full, the textbook rule, would write more on every deletion
to save clusters the library can reuse anyway; merging only when empty would
let a library that shrank keep a directory of nearly empty clusters.

### 3.5 Generations **[proposed]**

A kept generation is an entry of its own, beside the current one, with its
own extents and its own statistics. Its number is absolute: it is given once
and never changes, so replacing a member does not renumber its history. The
relative number a user sees is derived: -1 is the first kept entry after the
current one.

- **Replacing** a member adds an entry for the old copy, numbered from the
  current entry's X'30', and raises X'30' by one. Entries past `maxgens` are
  deleted and their clusters freed.
- **Recovering** generation *n* is a replacement whose data are *n*'s: its
  extents move to the current entry, and what was current is kept.
- **Deleting** a member deletes its kept entries too, and its aliases (3.6).

| Where the kept copies could be described | Cost |
|---|---|
| **entries of their own, beside the member's** | 129 octets each; a member list passes over them |
| a list inside the member's entry | the entry outgrows a quarter cluster at seven or so copies |
| a cluster per member for its history | 4096 octets for every member that has any history |

### 3.6 Aliases

**Deleting a member deletes its aliases** (Shmuel, 28 December 2026: "Delete
them too").

**[proposed]** In detail:

- The deletion reports each alias it removed, by name.
- Deleting an alias removes that entry alone; the member and its other aliases
  stay.
- An alias names its member and the member does not list its aliases, so a
  deletion finds them by reading the leaves once. Deleting is rare, and a list
  in the member's entry would be a second record of the same fact, to be kept
  in step.
- The aliases and the member go in one change (section 6). Where that needs
  more items than the journal header holds, the aliases go first and the
  member last, so that a crash in between leaves a member with fewer aliases
  and never an alias with no member.

## 4. Region 3: the members

A member occupies whole clusters, named by the extents in its entry. Its
octets are its data as the record format says, through the record I/O
service (recordio), not a copy of a file.

**A member may be split** (Shmuel, 28 December 2026: "never split costs
[s]pace reuse"). Insisting on contiguous clusters would mean a member could
be refused while the library had room for it, in enough pieces, which is the
reuse the requirement asks for turned off. So a member takes whatever free
clusters there are, in as many extents as it needs, and the entry says where
they are.

**[proposed]** Allocation prefers one extent where one will do, and splits
only when no single extent is large enough. The data fill the extents in
order; the last cluster may be partly used, and X'02' in the entry says where
the data end. A member of no octets has no extents.

**[proposed]** Replacing a member writes the new copy to free clusters and
then frees the old one's, or keeps them as a generation. The old copy is never
written over, so a crash or a full disk in the middle of a save leaves the
member as it was. (An earlier draft had a longer replacement reuse the old
extents in place; that loses both copies if the save is cut short.) The price
is that both copies must fit for a moment.

**Where they do not fit, the library is expanded** (Shmuel, 28 December 2026:
"expand the library"): the stream is extended at its end by what is missing,
and the replacement goes ahead. **[proposed]** That holds past `allocated`
too, which is then raised to the clusters the library has, and the message
says so. The old copy's clusters go to the free list as always, so the room
gained is there for the next change. Only a full file system can stop a
replacement; the message then says how many clusters were wanted and how many
could be had, and the member is as it was.

### 4.1 The extent map **[proposed]**

The ninth and later extents are in a chain of `PDSM` clusters, 8 octets each
after the header, 508 to a cluster of 4096. Eight in the entry cost 64 octets
at most and only when they are used, so a member needs a map only once it is
in more pieces than that.

### 4.2 Finding a range of sequence numbers **[proposed]**

WYLBUR addresses lines by sequence number, and a range of them should not cost
reading the whole member. Shmuel's correction of 25 December 2026 is that both
ends are needed ("don't you need first and last sequence #"), since numbers
are sparse and a first number alone cannot say whether a wanted one lies in
this cluster or in the gap after it.

A member whose recorded numbering puts its numbers in ascending order may
carry a **sequence map**: a chain of `PDSQ` clusters with one 24-octet item
for each cluster of its data, in order.

| Offset | Length | Field |
|---|---|---|
| 0 | 8 | sequence number of the first record that begins in the cluster, in thousandths |
| 8 | 8 | sequence number of the last record that begins in it |
| 16 | 4 | offset in the cluster at which the first of them begins |
| 20 | 4 | how many records begin in it; 0 where a long record only passes through, and then the other fields are 0 |

A range is the run of clusters whose last number is not below its start and
whose first is not above its end; only the two end clusters are searched. The
entry's X'40' answers a range outside the member with no further read. The
counts also find a record by its physical position.

The map is beside the data and not in front of each cluster's octets, so the
member's data stay the member's and nothing else. It is optional and derived:
a writer that does not make one leaves X'41' out, and one that finds the
numbers out of order must leave out both. It is rewritten with the member.

## 5. Free space and reuse

"Space reuse" (his requirement of 24 December) means the clusters of a
deleted member return to this library's free space and are given to the next
member that fits.

Every cluster that is not the metadata, the journal header, a directory
cluster, a map cluster, a free-list cluster or part of a member is free, and
anything that needs a cluster -- a member, a
new directory cluster, a map cluster -- takes it from the same list.

**[proposed]** The free list is a list of extents, first cluster and count,
held in the metadata up to a fixed number of them, with the overflow in a
cluster of its own whose number the metadata carries. Allocation takes the
smallest extent that holds what is wanted whole, and otherwise fills from the
largest extents until the request is met; adjacent extents are merged when
anything is deleted. Because members may be split and the directory may grow,
nothing has to be moved to make room, and the original's compress is an
emulation that does nothing but report.

**[proposed]** In detail:

- The metadata holds up to 64 free extents as `free` lines. The rest are in a
  chain of `PDSF` clusters, 8 octets each after the header. The order of the
  extents means nothing; a program that opens the library to change it reads
  them all and sorts them in memory.
- When the free list cannot meet a request, the stream is extended at its end
  and the new clusters join the list, up to `allocated` where that is stated.
  Replacing a member goes past `allocated` and raises it (section 4); adding
  one does not, and is refused there. When the file system is full, either is
  refused. A refusal names what was wanted, what is free and which limit was
  met.
- Clusters freed by a change can be used by the next change, not by the same
  one (section 6).
- The free list can always be rebuilt: it is what the directory does not
  reach. Section 7 uses that as the check on it.

## 6. Changing a library without breaking it **[proposed]**

### 6.1 The problem, and the choice

One save changes several clusters: a leaf, perhaps its neighbour and an index,
the free list, the metadata. A crash between two of those writes would leave
a directory pointing at clusters the free list is giving away. Three ways to
prevent it:

| | What a save writes | Here |
|---|---|---|
| nothing special | each cluster once | **no**: a crash can lose members that were not being saved |
| copy on write: changed clusters go to new places, up to a new root | the changed clusters and every index above them | **no**: the leaves are chained, so moving one changes its neighbours, which moves them, and so on along the directory |
| **a journal: new contents are written aside, then copied into place** | each changed cluster twice, and the journal header twice | **yes**: clusters keep their numbers, so the chain and the pointers stand |

Only the library's own structure is written twice. A member's data are
written once, because they go to clusters that were free (section 4).

### 6.2 The protocol

Cluster 1 is a `PDSJ` cluster. Each item is 16 octets: the cluster to be
changed, the cluster holding its new contents, the CRC-32C of those contents,
and 4 reserved. No items means that no change is pending.

1. Write the member's data, and any new directory, map or free-list cluster,
   to clusters that were free when the change began. Write the new contents of
   every cluster already in use -- the metadata among them, with `change`
   raised by one -- to other clusters that were free and stay free. **Flush.**
2. Write the journal header naming them. **Flush.** The change is now made.
3. Copy the new contents into place. **Flush.**
4. Write the journal header with no items. **Flush.**

"Flush" is the operating system's request to put the file's data on the
device, not merely to hand it to the system.

The copies of step 1 may lie past the end of the library, beyond `allocated`,
and are cut off afterwards: otherwise a full library could not have a member
deleted. A change that needs more items than cluster 1 holds (254 at 4096
octets) is done as several changes, each leaving the library whole.

**On opening**, a program reads the journal header:

- no items: nothing to do;
- items, and the header's check value is right: do steps 3 and 4. Doing them
  twice does no harm. A program that may not write reads each named cluster
  from its copy instead;
- the check value is wrong: the crash came during step 2, when nothing had
  been changed, or during step 4, when everything had. Either way the library
  is whole, and the header is written again with no items;
- the header is right and a copy does not match its CRC: the device did not
  keep the order it was asked for. The library is reported as malformed,
  naming the cluster, and nothing is written.

This was tried on a model before it was written down: two changes in a row,
the second reusing the first's clusters, stopped at every write with every
combination of the unflushed writes kept, lost or torn. All 86 cases came
back as the library before or after the change. Without the last flush of
step 4, 25 cases of a following change did not, which is why it is there.

### 6.3 Two programs at once

Reading a member is serialized against writing (Shmuel, 25 December 2026: "you
do need serialization to read a member"). A program holds a lock on the stream,
through the operating-system layer: shared while it reads the directory or a
member, exclusive for a change from its first write to its last flush. It
does not hold one between operations, so an editor with a member open does not
stop another program from saving a different one.

What a program remembers of the directory between operations is good only
while `change` in the metadata has not moved. It looks once each time it takes
the lock.

So a library may be open to several programs, and the leaves do not need the
B-link discipline: no reader ever walks a tree that is being changed. Where a
file system has no locks, or a library sits on a network share whose locks
cannot be relied on, the program says so and opens it for reading only unless
told otherwise.

Keeping two **editors** off the same member for the length of a session, as
ISPF's enqueue does, is not the format's business: nothing about it is in the
stream, where a crash would leave it behind.

## 7. Checking a library **[proposed]**

What a check verifies, each fault reported with its cluster and, where there
is one, the member:

1. the first two lines of the metadata, the level, and every required line;
2. the journal header; a pending change is finished first;
3. each header reached: its kind, level, own number and check value;
4. keys ascending within every leaf and along the chain, and each child's keys
   within its separators;
5. each entry's data length against its extents: enough clusters, and none to
   spare;
6. every alias naming a member that exists;
7. every cluster reached exactly once, from the metadata, the directory, a map
   or the free list. One reached twice is damage; one never reached is only
   lost room.

Lost room is returned by rebuilding the free list. A bad leaf costs its own
entries and no others, since its neighbours are reached through the index.
Data clusters carry no check value, so damage inside a member's data is not
detected. Nothing is repaired without being asked for.

## 8. What this changes elsewhere

- `--space` reports what the stream itself says, and its figures stop being a
  model: allocated, used, wasted and free are read from region 1 and the free
  list, not computed from file sizes.
- A member's attributes come from its directory entry only. There is no file
  to carry an extended attribute, so that path goes.
- Generations become clusters of their own, pointed at from the entry, rather
  than files beside the member.
- The code page service, the record I/O service and `Member_Names` are used
  unchanged. Nothing above the library layer needs to know which format it is
  reading: `Libraries.Library` is the interface either way.

- Names are folded by Unicode's rule. The present code folds with
  `Ada.Characters.Handling`, which is Latin-1, over UTF-8 octets, so today
  two spellings that differ only in the case of a letter outside ASCII are
  two members.

## 9. What is open

The four design questions that stood here are answered above: the entry
carries the octet length (3.2), and eight extents before a map (4.1); clusters
merge at two-thirds of one (3.4); and several programs may have a library
open, under a lock (6.3).

The three questions of behavior that followed them were decided by Shmuel on
28 December 2026: a member list is in code point order (3.1), deleting a
member deletes its aliases (3.6), and a library too small for both copies of a
member being replaced is expanded (4). No question is open; what is marked
**[proposed]** still waits for his approval.

---

The requirement ("design a library format", with space reuse and a structure
for deleting, inserting and replacing), the structure of the three regions,
the expandable directory, the splitting of members, the order of a member
list, the deletion of a member's aliases with it and the expansion of the
library for a replacement are Seymour J. Metz's
(H: Shmuel שמואל בן לייביש ולאה), given on 24 and 28 December 2026.
Everything else here -- which member of the B-tree family the directory is,
the extents and the map cluster, the free list and how it is allocated from, and every item
marked [proposed] -- was drafted by Claude on 28 December 2026 and is not his
until he approves it: the first draft by Claude (Opus 5), the layouts, the
key, generations as entries, the sequence map, the journal, locking and the
check by Claude (Opus 5.6).
