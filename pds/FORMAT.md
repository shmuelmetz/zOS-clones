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

Nothing here is built yet. What exists is the directory form (one file per
member), which stays as the working form until he says otherwise.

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
28 December 2026, already in the code for the directory form).

**[proposed]** Region 1 occupies cluster 0. Region 2 begins at cluster 1 and
occupies a whole number of clusters, recorded in region 1. Region 3 is every
cluster after it. A region boundary falls on a cluster so that nothing has to
be moved when a member is written, and so that a pointer is a cluster number
and not an octet offset.

## 2. Region 1: the metadata

Fixed length, one cluster, holding:

- the format name and the **architectural level**, as the first field, so
  that a reader refuses a level it does not know rather than misreading what
  follows (the standing rule: every visible major data structure states its
  level);
- the cluster size in octets, the one figure that cannot be deduced from
  anything else in the stream;
- the number of clusters the library has, and the number region 2 occupies;
- the code page the members' octets are in, by name, for the shared code page
  service;
- the default record format and length, which a member may override;
- the generation count;
- the free-space anchor (section 5).

**[proposed]** The region is text, in the project's own `keyword=value` form,
one field to a line, as the entry file of the directory form already is: a
user can read and repair it, which framework.md 4.1 asks of the directory
entry, and the cost over a packed header is one cluster.

## 3. Region 2: the library directory

One entry per member, each holding exactly what he listed:

1. **name** -- any Unicode alphanumeric, `#`, `$`, `@`, `_` (`Member_Names`),
   in UTF-8;
2. **pointer** -- the first cluster of the member, and the count of clusters
   it occupies, so that the member can be read without a chain walk, and the
   clusters can be returned to the free space when it is deleted;
3. **user data** -- what ISPF keeps: created, changed, version, lines, the
   user who changed it. The original's 62 octets of user data are this and
   nothing else;
4. **attributes** -- record format and length, the numbering (kind and where
   in the record), the code page where it differs from the library's, and the
   octet length of the member's data, which the cluster count cannot give.

**[proposed]** Entries are fixed length and the region is kept in name order,
so that a lookup is a binary search and the original's "directory blocks"
have a meaning here: a full directory is a real condition, reported as the
original reports it, rather than a figure that cannot be reached. A name
longer than the fixed field spills into a continuation entry.

## 4. Region 3: the members

A member occupies whole clusters, the first of which its entry points at. Its
octets are its data as the record format says, through the record I/O service
(recordio), not a copy of a file.

A member is never split: its clusters are contiguous. **[proposed]** This
costs fragmentation and buys a two-field pointer and a single read; the
alternative, a chain of clusters per member, buys packing and costs a walk.
The original is contiguous, and so is this.

## 5. Free space and reuse

"Space reuse" (his requirement of 25 December) means the clusters of a
deleted member return to this library's free space and are given to the next
member that fits.

**[proposed]** The free space is a list of extents -- first cluster and
count -- held in region 1 up to a fixed number of extents, with the overflow
written in a cluster of its own whose number region 1 carries. Allocation
takes the first extent that fits; adjacent extents are merged when a member
is deleted. The original's compress stays what it is in the code now: an
emulation, since nothing has to be moved to make room.

## 6. What this changes elsewhere

- `--space` reports what the stream itself says, and its figures stop being a
  model: allocated, used, wasted and free are read from region 1 and the free
  list, not computed from file sizes.
- A member's attributes come from region 2 only. The extended-attribute path
  of the directory form has no place here, because there is no file to carry
  an attribute.
- Generations become clusters of their own, pointed at from the entry, rather
  than files beside the member.
- The code page service, the record I/O service and `Member_Names` are used
  unchanged. Nothing above the library layer needs to know which format it is
  reading: `Libraries.Library` is the interface either way.

## 7. What is open

- Whether this format replaces the directory form, or is the stored form with
  the directory form kept as the working form, in the way the original has a
  sequential form and an unloaded form beside the partitioned one.
- Whether a library must be a regular file, or may be a device or a raw
  volume, which is what the original's data set on DASD actually is.
- Whether the directory region may grow, and if so whether region 3 is moved
  or a continuation region is chained.

---

The requirement ("design a library format", with space reuse and a structure
for deleting, inserting and replacing) and the structure of the three regions
are Seymour J. Metz's (H: Shmuel שמואל בן לייביש ולאה), given on 24 December
2026 and spelled out on 28 December. Everything else here -- the regions'
layout, the pointer as first cluster and count, the fixed-length entries in
name order, the extent list and its first-fit allocation, and every item
marked [proposed] -- was drafted by Claude (Opus 5) on 28 December 2026 and
is not his until he approves it.
