# The simulated PDS: the requirements

These are Shmuel's. He gave them on **24 December 2026, 14:53 EST**
(19:53 UTC), as a "Todo:" list, and repeated them on 28 December with two
corrections. His words, verbatim, as pasted:

> Design a library format and API for mainframe-derived projects
>
> - Member names may use any Unicode alphanumeric, #, $, @, \_
> - library carries default record length
> - member carries record length
> - member may have 8 character sequence #
> - data structure for deleting/inserting/replacing
> - space reuse
> - use cases ISPF, Wylbur

with, on 28 December, two corrections to what had been built by then:

> sequnce #: do you believe in magic?
>
> library: generations, statistics

The first says that a sequence number is **recorded**, not divined. The code
had a default of columns 73 to 80, and a `--seq` option that took a file and
assumed a field was there; that is magic, and it is gone. A member either
records that it has a sequence number, and where, or it has none, and a
reader that is told to take one from columns nobody recorded must say so
rather than guess.

The second adds generations and statistics to what the **library** carries,
beside the default record length.

## What a library is: its structure

The structure below is what the list of 24 December asks for. Its two
unbuilt items -- "space reuse" and "data structure for
deleting/inserting/replacing" -- are operations on a pool of clusters inside
one stream, and the directory form has no such pool. Shmuel spelled the
structure out on 28 December 2026 only because the code had gone another way.
His words, verbatim:

> the file system has no entry for a member
>
> directory entry points to library
>
> library is a byte stream in a file system
>
> library contains
>
> 1. metadata, e.g., code page
> 2. library directory. each entry contains
>    1. name
>    2. pointer
>    3. user data
>    4. attributes
> 3. remaining clusters
>    1. members
>    2. free pace

So a library is **one byte stream**. The file system knows the library and
nothing else: its directory entry points to the library, and no member of
the library has an entry of its own. Inside the byte stream there are three
regions: the metadata that belongs to the library as a whole, such as its
code page; the library's own directory, whose entries carry a member's name,
a pointer to where the member is, the user data ISPF keeps, and the member's
attributes; and the remaining clusters, which hold the members themselves
and the free space among them.

A deleted member's clusters go back to the free space of this library, where
the next member can have them. The cluster is the unit of that pool, which is
why the allocation unit is the library's own and travels with it.

## The gap between this structure and what is built

The code does not do this. `Libraries.PDS` makes a library a **directory of
the file system** and each member a **file in it**, so:

- every member does have a file system entry of its own, which is exactly
  what the structure above says a member has not;
- the library's directory is a text file among the members, `PDSDIR`, rather
  than a region of one stream, and a member's attributes may also sit in that
  member's own extended attribute;
- there is no pointer, because the file system supplies the name-to-data
  mapping that a pointer exists to give;
- the clusters, the free space and the space reuse are **modelled, not
  allocated**: `--space` reports allocated, used, wasted and free clusters
  from the entry file's `allocated=` and the members' sizes, and a deleted
  member's room returns to a figure, not to a pool this code owns.

framework.md 4.1 records the choice of the directory form as a decision, for
the reason that a member in one container file "could not be opened by
anything but us". That reason stands on its own, but it is a decision about
a *working* form, and it does not describe the structure above. Both can
exist -- the original has a sequential form and an unloaded form beside the
partitioned one -- but they are two formats, and only one of them is the
library this section defines.

The format itself is specified in [FORMAT.md](FORMAT.md), written from this
structure: the three regions, what the metadata holds, what a directory entry
holds, how a member occupies clusters, and how deleted clusters return to the
library's free space. Everything that document decides beyond what Shmuel
stated is marked **[proposed]**, to be overruled before code is written
against it.

**Still open:** whether this format replaces the directory form or stands
beside it as the stored form, with the directory form kept as the working
form -- the original has a sequential and an unloaded form beside the
partitioned one. Nothing in the code has changed meanwhile.

## Where each one stands

| Requirement | State | Where |
|---|---|---|
| Member names: any Unicode alphanumeric, `#`, `$`, `@`, `_` | done | `Member_Names` |
| Library carries default record length | done | `Libraries.PDS`, the entry file's header |
| Library carries generations | done: the number is part of the library definition, with rotation on write and recovery | `Libraries.PDS.Generation_Count`, `Generation_Content`, `Recover_Generation` |
| Library carries statistics | done | the entry file, per member (`Members.Statistics`) |
| Member carries record length | done | `Members.Member_Attributes.Length` |
| Member may have 8-character sequence number | done, with nothing assumed | `Numbering`, `Members.Numbering_Kind` |
| Data structure for deleting, inserting, replacing **lines** | not here: the editors' shared workspace holds it (framework.md 4.2) | -- |
| Data structure for deleting, inserting, replacing **members' space** | **not done**, for the same reason: the directory form leaves it to the file system, so there is no structure here to delete from, insert into or replace within. [FORMAT.md](FORMAT.md) sections 3 to 5 specify it | -- |
| Deleting, inserting, replacing **members** | done | `Libraries.PDS.Add_Member`, `Replace_Member`, `Delete_Member` |
| Space management and reuse | **not done**: the figures are modelled, not allocated. The directory form has no pool of clusters to reuse: a deleted member's room returns to an arithmetic result, not to space this code owns. Answered only by the byte-stream format ([FORMAT.md](FORMAT.md) section 5) | -- |
| Use case: ISPF | numbering, statistics, record format and length done | `Numbering`, `Libraries.PDS` |
| Use case: Wylbur | the edit format is read, numbers and all | `Sources.Wylbur` |

## Lines are the workspace's, not the library's

Shmuel, 28 December 2026: "Operations on lines [are] needed for workspaces but
they need not be [in the] simulated pds".

So the structure for deleting, inserting and replacing **lines** does not
belong here. A workspace is what an editing session works in -- ISPF's edit
work data set, WYLBUR's active file -- and it is the thing that holds lines in
an order, renumbers them, remembers which were changed, and can be abandoned
without touching what it was read from. The library's part is to hand over a
member's octets and to take new octets back.

What the library does keep is the member-level form of those operations:
deleting, inserting and replacing a **member**, and the space reuse that
follows, because a library that is only ever read never frees anything. A
workspace does not relieve it of that (Shmuel, 28 December 2026: "workspace
needed for both ispf and wylbur, but still need space management for
added/deleted/replaced members"); the two are separate pieces of work, and
both are needed. The workspace is one package for both editors, by the same
ruling.

That division also decides where the two numbers live. A physical line number
is the workspace's, since it is position in the workspace as it stands; a
sequence number is the member's, read from what was stored and written back
when the workspace is saved.

"Not yet" above means not written, not undecided.

## What is not magic

Nothing about a member is inferred from its octets or its name:

- a member has a sequence number only if its entry says so;
- where that number sits follows from the numbering the entry records and the
  record format the entry records -- ISPF's standard field is the last eight
  columns of a fixed-length record and the first eight of a variable-length
  one, so with no record format recorded the question has no answer and is
  refused, named;
- a record length comes from the member's entry, or from the library's
  default where the member has none;
- a code page comes from the entry or from the file system's attribute, and
  where those disagree the disagreement is reported rather than resolved.

Written by Claude (Opus 5) for the zOS-clones project, 28 December 2026.
