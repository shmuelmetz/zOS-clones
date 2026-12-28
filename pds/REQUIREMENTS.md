# The simulated PDS: the requirements

These are Shmuel's, written on 25 December 2026 and repeated to Claude on
28 December. His words, verbatim:

> Design a library format and API for mainframe-derived projects
>
> - Member names may use any Unicode alphanumeric, #, $, @, \_
> - library carries default record length
> - member carries record length
> - member may have 8 character sequence #
> - data structure for deleting/inserting/replacing
> - space reuse
> - use cases ISPF, Wylbur

with, on 28 December, two corrections to what had been built:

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
| Deleting, inserting, replacing **members** | done | `Libraries.PDS.Add_Member`, `Replace_Member`, `Delete_Member` |
| Space management and reuse | done: a free list, reused at once; the original's compress kept only as an emulation | `Libraries.PDS`; framework.md 4.1 |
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
