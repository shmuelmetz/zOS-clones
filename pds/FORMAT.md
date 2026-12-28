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
- the number of clusters the library has, and the number of the directory's
  root cluster, which is an entry cluster until the first split makes it an
  index;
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

What the access is, first:

- a library is opened and then asked for many names: the editor's member
  list, a concatenation's search, a copy of everything;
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
here because the access asks for exactly what such a structure does: a lookup reads one cluster per level, three or four for any library
this will see; a listing walks the entry clusters in order, no sorting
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
| chain of clusters, searched | every cluster until found | one cluster, appended | not kept |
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
| B-link tree | each node points at its right neighbour, so a reader need not lock the path above it | **not yet**: it buys concurrent readers against a writer, and nothing in this project has said whether a library may be open to two programs at once. The neighbour pointer is in the leaves anyway (below), so the road is open |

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
- How full a cluster must fall before it is merged with its neighbour: at
  once when it empties is simplest, half-full is the textbook rule, and with
  B* redistribution two-thirds is the matching figure. The difference is
  writes on delete against clusters held idle.
- Whether a library may be open to two programs at once, which is what
  decides whether the leaves need the B-link discipline or only the
  neighbour pointer they already have.

---

The requirement ("design a library format", with space reuse and a structure
for deleting, inserting and replacing), the structure of the three regions,
the expandable directory and the splitting of members are Seymour J. Metz's
(H: Shmuel שמואל בן לייביש ולאה), given on 24 and 28 December 2026.
Everything else here -- which member of the B-tree family the directory is,
the extents and the map cluster, the free list and how it is allocated from, and every item
marked [proposed] -- was drafted by Claude (Opus 5) on 28 December 2026 and
is not his until he approves it.
