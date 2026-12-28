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
| Library carries generations | recorded; rotation on write still to come | `Libraries.PDS`, header and member entry |
| Library carries statistics | done | the entry file, per member (`Members.Statistics`) |
| Member carries record length | done | `Members.Member_Attributes.Length` |
| Member may have 8-character sequence number | done, with nothing assumed | `Numbering`, `Members.Numbering_Kind` |
| Data structure for deleting, inserting, replacing | not yet | -- |
| Space reuse | not yet | -- |
| Use case: ISPF | numbering, statistics, record format and length done | `Numbering`, `Libraries.PDS` |
| Use case: Wylbur | the edit format is read, numbers and all | `Sources.Wylbur` |

"Not yet" means not written, not undecided: the next slice is the editing
structure (delete, insert, replace) and the space reuse that follows from it,
because a library that is only read never frees anything.

## What is not magic

Nothing about a member is inferred from its bytes or its name:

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
