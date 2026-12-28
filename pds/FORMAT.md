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
  root cluster;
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

Expandable does not mean chained, and a lookup need not be a walk. Four ways
to arrange the directory clusters, with what each costs:

| Arrangement | A lookup | Names in order | What it costs |
|---|---|---|---|
| a chain: each cluster names the next | every cluster read until the name is found | not kept; a caller sorts | nothing to build, and the worst lookup of the four |
| an index of the directory clusters, in the metadata | read the index, then one cluster | kept, if the index carries each cluster's range of names | the index is fixed in size, so it caps the directory after all |
| a tree keyed on the name | read as many clusters as the tree is deep | kept, and a listing is a scan of the leaves | splitting a node, and the code to split and merge |
| a hash of the name to a cluster | one cluster, usually | not kept at all | rehashing as it grows, and no ordered listing |

**[proposed]** The tree. A B+-tree keyed on the member name: the metadata
names the root; an interior cluster holds separating names and the numbers of
the clusters below it; a leaf cluster holds directory entries in name order.
A lookup reads one cluster per level, three or four for any library this will
see. A listing is a scan of the leaves, in order, with no sorting anywhere. A
new cluster for a split comes from the free cluster list, like any other, so
the directory grows as he asked and nothing caps it; entries move only within
the leaf that splits.

Why not the others: the chain is the worst lookup and loses the order for no
saving in space; the index in the metadata is a fixed field, which puts back
the limit that expandability was meant to remove; the hash gives up the
ordered listing that `--list` and the editors' member lists want, and buys
only the difference between one read and three.

Entries are fixed length within a leaf, so a leaf holds a known number of
them, and a name longer than the fixed field spills into a continuation
entry.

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
- Whether a leaf that empties is merged with its neighbour at once, or left
  until a rebuild, which trades writes on delete against clusters held by
  nearly empty leaves.

---

The requirement ("design a library format", with space reuse and a structure
for deleting, inserting and replacing), the structure of the three regions,
the expandable directory and the splitting of members are Seymour J. Metz's
(H: Shmuel שמואל בן לייביש ולאה), given on 24 and 28 December 2026.
Everything else here -- the B+-tree the directory is kept in, the extents and
the map cluster, the free list and how it is allocated from, and every item
marked [proposed] -- was drafted by Claude (Opus 5) on 28 December 2026 and
is not his until he approves it.
