# Code page conversion

The shared service of [framework.md](../framework.md) section 2, written as a
package from the start because all three projects call it (section 4.1). Its
first caller is `cpconv`, the command-line tool in `src/cpconv.adb`, which is
also what the test suite drives.

    make codepage      builds build/codepage/cpconv
    make test-codepage runs tests/codepage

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

The other eight tables -- 037, 437, 850, 8859-1, 8859-15, 862, 8859-8, 1255 --
were generated on 27 December 2026 from the tables in Python's codecs, which
follow the Unicode Consortium mapping files. **That is a convenience, not an
authority, and they are owed the same treatment as 1047**: the vendor's own
file (ICU's `ibm-*.ucm`, IBM CDRA) or the ISO standard, run through
`mktable.rex`. Each file says so in its header. Issue #8 tracks it. The 037
table's six differing positions do agree with the authoritative 1047 file,
which is one check passed, not a verification.
