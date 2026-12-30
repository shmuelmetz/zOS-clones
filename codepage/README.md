# Code page conversion

The shared service of [framework.md](../framework.md) section 2, written as a
package from the start because all three projects call it (section 4.1). Its
first caller is `cpconv`, the command-line tool in `src/cpconv.adb`.

    make codepage      builds build/codepage/cpconv and its test program
    make test-codepage runs tests/codepage

`tests/t_codepages.adb` tests the service by calling it; what the command
itself does -- what `--show` prints, the file `--convert` writes, how a page
that is not there is reported -- is `tests/codepage/t-codepages.rex`
(framework.md section 8, rule 13).

    cpconv --show <page> <tabledir>
    cpconv --convert <from> <to> <tabledir> <infile> <outfile>

## The rules it keeps

- **Never guess silently.** There is no default page and no fallback. A table
  that is not there is an error naming the page and the file.
- **An unchanged file is written back octet for octet.** A octet the source page
  leaves undefined is carried as itself. Nothing is substituted: there is no
  U+FFFD anywhere in this package, because a replacement character is a
  substitution.
- **A character the target cannot hold stops the run**, naming the octet, its
  code point, the page and the offset -- it is never dropped or approximated.
  The code point is written as Unicode writes it, `U+20AC` and not the decimal
  `8364`, and an octet as the table file writes it, `A1` and not `161`.
- **A refusal goes through the diagnostics service**, like every other
  project's, so that a long file name does not push the detail past the 200
  characters an exception message holds; and `cpconv` reports it with its own
  name in front, rather than leaving the run-time to print
  `raised CODE_PAGES.NOT_FOUND` over a user's work.

## The tables

`tables/*.tbl` are data files, one line per octet: the octet in hex, then the
code point in hex or `undefined`. Every octet has a line; a table missing one is
rejected.

**Provenance, and what is still owed.**

`1047.tbl` is made from `ucm/ibm-1047_P100-1995.ucm` by `mktable.rex`, this
directory's ooRexx generator, which inverts the ICU charset file's round-trip
mappings and rejects a octet claimed twice. That file is ICU's, built by IBM's
own `rptp2ucm` from the registration source files 34B00417.RPMAP100 and
041734B0.TPMAP100, so the mapping is the vendor's. Fallback mappings in it are
dropped: a fallback puts a second character on a octet already used, which is a
substitution.

    rexx codepage\mktable.rex ucm\ibm-1047_P100-1995.ucm 1047 tables\1047.tbl

**037 and 1047 differ in six positions** -- 5F, AD, B0, BA, BB and BD -- and
the brackets are among them: `[` is BA in 037 and AD in 1047, `]` is BB and BD.
That is what section 2 means by damage without an error message, and
`tests/codepage` asserts all six.

**All nine tables now come from the vendor's or the standard's own file**
(28 December 2026, Shmuel: "Remake them"; issue #8). Each page's authority is
whoever defines that page -- IBM through ICU's charset data for 037 and 1047,
the Unicode Consortium's mapping of the ISO standard for 8859-1, 8859-8 and
8859-15, and Microsoft's own published table for 437, 850, 862 and 1255 --
and each file is recorded with its URL and its SHA-256 in
[ucm/PROVENANCE.md](ucm/PROVENANCE.md), which also sets out the three places
the sources disagree and why each was decided as it was. `mktable.rex` reads
both source formats, telling them apart by what is in the file.

Every regenerated table carries exactly the mappings the earlier
Python-derived ones did, so that work is confirmed rather than corrected. What
has changed is that the tables can now be checked against their sources, which
is what makes them usable on anyone's data.
