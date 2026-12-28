# Inventory

Framework section 6, rule 2 asks for an inventory before code, and section 8,
rule 5 makes an entry part of every change. This file is where the entries go,
and this page says what an entry is.

An inventory entry answers four things about one facility of the original:

| Field | What it holds |
|---|---|
| Facility | The command, service, control word or option, under the name the original gives it |
| Behavior | What the original does, in our own words, from the manual -- never from anyone's source |
| Interface | How it is called: operands, parameters, return codes, the conditions it raises |
| Source | The manual and the page, with the FORM code where IBM has one |
| Ours | `same`, `different` or `omitted`, and where a user meets the difference |

`different` and `omitted` are documented twice, as section 8.2 requires: in
the inventory, and where the user will meet it.

An entry is written before the code it describes, and is part of the same
change. An entry whose `Ours` column is empty is a facility nobody has built
yet, which is how this file doubles as the list of what is left.

## Format

One table per project, under a heading for the project, ordered as the
original's manual orders the facility -- not alphabetically, and not by the
order we happen to build things.

| Facility | Behavior | Interface | Source | Ours |
|---|---|---|---|---|

## DCF

No entries yet.

## ISPF

The inventory comes from the z/OS 3.2 ISPF manuals, as
[ispf.md](../ispf/ispf.md) says.

### The data model

The behavior column is written from the manuals named in the source column;
nothing here comes from anyone's source code. `Ours` reads `planned` where the
specification settles it but no code exists yet -- framework.md section 4.1,
"The data model".

| Facility | Behavior | Interface | Source | Ours |
|---|---|---|---|---|
| Partitioned data set | A directory of members in one data set; a member is addressed by name, and the directory holds an entry per member and per alias | Allocation attributes (RECFM, LRECL, BLKSIZE, directory blocks); members opened by name | *z/OS DFSMS Using Data Sets*, chapter on partitioned data sets | **different**, planned: a library is a directory and a member a file in it, so there is no 8-octet name limit and no compaction; the directory entry is kept as a file of its own |
| Member statistics (SPF statistics) | Version and modification level, creation and last-change date and time, current, initial and modified line counts, and userid, kept in the directory entry; optional, and absent for a member never edited under ISPF | ISPF library access services (LMMSTATS, LMMLIST), and the member list | *ISPF Services Guide*, LMMSTATS and LMMLIST | **same**, planned: the same fields, in our own directory entry; a member without them reports blanks, and statistics a PC editor cannot maintain are recorded as unknown rather than as zero |
| Member generations | A member may keep earlier generations, retrieved by a relative number | ISPF library access services; the generation operand on EDIT and member list commands | *ISPF Services Guide*; *ISPF User's Guide Volume II* | **same**, planned: numbered relative to the current generation, 0 for current and negative backwards, with the count a property of the library and reached only through the package, never by naming a file. The original's physical organization is not promised |
| Alias | A second name in the directory for an existing member | Directory entry; ISPF member list shows the alias | *z/OS DFSMS Using Data Sets* | **same**, planned: the entry names the member it is an alias of |
| Concatenation | Several libraries searched in order for a member | ISPF library access services (LMINIT with a list); DD concatenation | *ISPF Services Guide*, LMINIT | **different**, planned in part -- what a concatenation means when the parts carry different code pages is section 4.1, "Still to decide", item 3 |
| ENQ serialization | A member or data set is serialized across the system | ISPF does the ENQ; a conflict is reported to the user | *ISPF Services Guide* | **different**: no system-wide ENQ exists here, so the package locks, and a lock that cannot be taken is reported with the name of the library or member and what holds it |

## Wylbur

No entries yet. Two manuals describe different programs -- NIH Extended
WYLBUR and SuperWylbur -- so an entry names which one it is from, and where
they differ it says both.

## Record I/O: blocking, and what a record is

**Difference from the original.** A record here is what RECFM and LRECL
define, and nothing else. Three differences a user may meet:

1. **Blocking is not simulated, and BLKSIZE has no relevance.** F and FB give
   the same records, and so do V and VB: a block says how many records reach
   a device in one write, and a PC has no such device -- its unit is the
   sector, chosen by the file system. Nothing here takes a BLKSIZE as input.
   A member brought from a real data set may carry one as a datum about its
   origin, for writing back; it changes nothing that is read.
2. **Spanned records are refused, not read.** A record whose descriptor
   carries segment flags is reported by name. Reading one as unspanned would
   truncate it, and truncating data silently is worse than declining.
3. **An undefined octet stops a conversion.** Where the original's utilities
   would substitute, this service names the octet, its position and the page.
   A caller that wants the octets can have them: it asks for the record and
   does not ask for text.

Where a user meets each: a member with RECFM=VBS, a conversion of a member
holding octets its code page does not define, and any place BLKSIZE is
expected to change what is read.
