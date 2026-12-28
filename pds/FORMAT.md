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
occupies cluster 0. Everything after it -- directory clusters and member
clusters alike -- is allocated from the free cluster list, so there are no
region boundaries to move and no reserved area to run out of. A pointer is a
cluster number, never an octet offset.

## 2. Region 1: the metadata

Fixed length, one cluster, holding:

- the format name and the **architectural level**, as the first field, so
  that a reader refuses a level it does not know rather than misreading what
  follows (the standing rule: every visible major data structure states its
  level);
- the cluster size in octets, the one figure that cannot be deduced from
  anything else in the stream;
- the number of clusters the library has, and the directory's own extents
  (first cluster and count, as a member's are), so that the directory grows
  from the free list exactly as a member does;
- the code page the members' octets are in, by name, for the shared code page
  service;
- the default record format and length, which a member may override;
- the generation count;
- the free-space anchor (section 5).

**[proposed]** The region is text, in the project's own `keyword=value` form,
one field to a line: a user can read and repair it, which framework.md 4.1
asks of a library's own bookkeeping, and the cost over a packed header is one
cluster.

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
   user who changed it. The original's 62 octets of user data are this and
   nothing else;
4. **attributes** -- record format and length, the numbering (kind and where
   in the record), the code page where it differs from the library's, and the
   octet length of the member's data, which the cluster count cannot give.

**The directory is expandable** (Shmuel, 28 December 2026): when a directory
cluster is full, another is taken from the free cluster list, so the only
limit on the number of members is the space in the library. The
original's fixed directory, and its "directory full" condition, are not
reproduced: nothing here has to be decided when the library is created.

### How the directory is found and kept in order

The first question is not which structure, but **what the access actually
is**. For this format it is:

- a library is opened, and then asked for many names: the editor's member
  list, a concatenation's search, a copy of everything;
- the whole directory is small. At one cluster of 4096 octets and an entry of
  about 128 octets, a cluster holds some thirty entries, so a thousand-member
  library has a directory of about 33 clusters, 132 KiB. Reading all of it
  costs one sequential read of a few dozen clusters;
- a member's statistics change on every save, which rewrites one entry in
  place and moves nothing;
- members are added and deleted far less often than they are read.

With that, the structure follows: **the directory is a stream inside the
library**, allocated exactly as a member is -- an extent list in the
metadata, clusters from the free list -- holding fixed-length entries in name
order. It is read whole when the library is opened and indexed in memory;
a lookup is then a search in memory, not a read; a listing is the directory
as it sits; an entry's statistics are rewritten in the one cluster that holds
it; and adding or deleting a member shifts entries within the stream and
rewrites the clusters from the insertion point on.

**[proposed]** That shift is the cost, and it is bounded: a thousand-member
directory is 33 clusters, so the worst insertion rewrites 132 KiB, in a
library that is being written to anyway. An insertion is rare against the
reads it pays for, and nothing else in the format needs code of its own:
the extent list, the free list and the paged read are already there for
members.

Where it stops being right: when the directory is too large to read whole --
tens of thousands of members, or a library opened only to fetch one member --
the shift and the read both tell. The answer then is not a different
structure but one more thing on the front of the same stream: a page index,
the highest name in each cluster, which makes a lookup two reads and an
insertion a rewrite of one cluster and the index. That is one level of a
B-tree without the machinery, and it can be added without changing anything
written here, since the directory's own extents already say where its
clusters are.

The four arrangements, for the record, with what each costs:

| Arrangement | A lookup | Names in order | What it costs |
|---|---|---|---|
| the directory as a sorted stream, read whole | in memory, after one sequential read | kept, and already sorted | shifting entries when a member is added or deleted |
| the same, with a page index of highest names | two reads, without reading it all | kept | the index is rewritten with the page |
| a B+-tree keyed on the name | one read per level | kept; a listing scans the leaves | splitting and merging nodes, and the code for both |
| a hash of the name to a cluster | one read, usually | not kept at all | rehashing as it grows, and no ordered listing |

A B-tree is the familiar answer, and it is the right one when a directory
cannot be read whole and must be searched where it lies. That is not this
case: a library's directory is read whole at the point the library is opened,
which is what the code does today with its entry file, and a structure for
searching on disk would buy nothing that a sequential read has not already
bought. The tree stays in the table because the page index is its first level
and the road from one to the other is open.

Entries are fixed length, so a cluster holds a known number of them, and a
name longer than the fixed field spills into a continuation entry.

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
only when no single extent is large enough; a member that is replaced by a
longer one keeps the extents it has and takes another for the remainder,
rather than being moved.

## 5. Free space and reuse

"Space reuse" (his requirement of 25 December) means the clusters of a
deleted member return to this library's free space and are given to the next
member that fits.

Every cluster that is not the metadata, a directory cluster, a map cluster or
part of a member is free, and anything that needs a cluster -- a member, a
new directory cluster, a map cluster -- takes it from the same list.

**[proposed]** The free list is a list of extents, first cluster and count,
held in the metadata up to a fixed number of them, with the overflow in a
cluster of its own whose number the metadata carries. Allocation takes the
smallest extent that holds what is wanted whole, and otherwise fills from the
largest extents until the request is met; adjacent extents are merged when
anything is deleted. Because members may be split and the directory may grow,
nothing has to be moved to make room, and the original's compress is an
emulation that does nothing but report.

## 6. What this changes elsewhere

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

## 7. What is open

- Whether a member's entry should carry the octet length of its data as well
  as its extents, or whether the last extent's partial cluster should record
  it, which costs a read to find the length.
- How many extents an entry holds before a map cluster is needed: too few
  wastes a cluster on a map, too many wastes directory space on members that
  are never split.
- At what number of members the page index earns its place, which is a
  measurement to make once there is something to measure rather than a guess
  to write down now.

---

The requirement ("design a library format", with space reuse and a structure
for deleting, inserting and replacing), the structure of the three regions,
the expandable directory and the splitting of members are Seymour J. Metz's
(H: Shmuel שמואל בן לייביש ולאה), given on 24 and 28 December 2026.
Everything else here -- the directory as a sorted stream with its own
extents, the extents and the map cluster, the free list and how it is allocated from, and every item
marked [proposed] -- was drafted by Claude (Opus 5) on 28 December 2026 and
is not his until he approves it.
