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

No entries yet. The inventory comes from the z/OS 3.2 ISPF manuals, as
[ispf.md](../ispf/ispf.md) says.

## Wylbur

No entries yet. Two manuals describe different programs -- NIH Extended
WYLBUR and SuperWylbur -- so an entry names which one it is from, and where
they differ it says both.
