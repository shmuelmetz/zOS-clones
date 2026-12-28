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
- **An unchanged file is written back byte for byte.** A byte the source page
  leaves undefined is carried as itself. Nothing is substituted: there is no
  U+FFFD anywhere in this package, because a replacement character is a
  substitution.
- **A character the target cannot hold stops the run**, naming the byte, its
  code point, the page and the offset -- it is never dropped or approximated.

## The tables

`tables/*.tbl` are data files, one line per byte: the byte in hex, then the
code point in hex or `undefined`. Every byte has a line; a table missing one is
rejected.

**Provenance.** Generated 27 December 2026 from the tables in Python's own
codecs (`cp037`, `cp437`, `cp850`, `iso8859_1`, `iso8859_15`, `cp862`,
`iso8859_8`, `cp1255`), which follow the Unicode Consortium mapping files.
Each file carries the same note in its header. **They have not been verified
against the vendors' own tables** -- IBM CDRA for the EBCDIC and PC pages, the
ISO standards for the 8859 pages -- and must be before they are used on
anyone's data.

**EBCDIC 1047 is missing.** Section 2 names 037 and 1047 together, because
they differ in the brackets and a few other characters and the wrong choice
damages source code without any error message. Python has no 1047 codec, and
the table is not reconstructed from memory here: the service refuses a page it
has no table for, which is the correct behavior, and the table has to come from
an authoritative source. Issue #8.
