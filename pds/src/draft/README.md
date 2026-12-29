# Draft classes: one per archive format

These are **drafts of specifications**, written on 28 December 2026 at
Shmuel's word: "draft the library abstract class and the concrete class for
each archive format, including pds". They are package specifications with no
bodies, so **this directory is not on `Source_Dirs`** in `pds.gpr` and nothing
here is compiled, built or tested. Moving one into `../` is a change of its
own, with its body, its test and its inventory entry, per framework.md section
8.

What is already built, and therefore not here: `Libraries` (the abstract
class, `../libraries.ads`), `Libraries.PDS` (a directory whose files are the members), `Libraries.
Filed` (the abstract class for a format held in one file) and `Libraries.Tar`.

| Draft | Format | Statistics |
|---|---|---|
| `libraries-stream.ads` | this project's own library format (../../FORMAT.md) | Native |
| `libraries-iebcopy.ads` | an IEBCOPY unload | Native, the original's own layout |
| `libraries-xmit.ads` | TSO TRANSMIT, an unload in control records | Native, through the unload |
| `libraries-aws.ads` | an AWS tape image | Inherited from what was dumped |
| `libraries-zip.ads` | zip | By_Extension, the entry comment |
| `libraries-sevenzip.ads` | 7z | None |
| `libraries-terse.ads` | TERSE (.trs): TRSMAIN and AMATERSE | Native for a tersed PDS, whose directory comes with it; None for a tersed sequential data set. The data set's attributes survive either way |
| `libraries-compressed.ads` | gz, bz2, xz, Z | Inherited from the archive inside; for a single member, By_Extension in gz (its header has extra subfields), None in the others |

What each format keeps, and the mapping it keeps it in, is
[../../FORMATS.md](../../FORMATS.md). These specifications carry no mapping of their
own: they point at that document, so that there is one place where a mapping
is stated and one place to correct it.

Written with LLM assistance from Claude (Opus 5) for the zOS-clones project.
An LLM is a tool, not an author.
