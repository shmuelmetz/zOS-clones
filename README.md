# zOS-clones

Specifications for new, open-source implementations of three pieces of
mainframe software on Linux, macOS, Windows and BSD, in that order.

| Project | Directory | What it is |
|---------|-----------|------------|
| DCF | [dcf](dcf/document-processor.md) | A document processor for SCRIPT/DCF and the tag languages built on it |
| ISPF | [ispf](ispf/ispf.md) | A full-screen environment like ISPF: edit, view, dialogs, utilities |
| Wylbur | [wylbur](wylbur/wylbur.md) | An editor with at least the functions of SuperWylbur |

The three are independent. Each has its own design, code, syntax and
schedule, and none waits for another. They share the constraints in
[framework.md](framework.md) -- languages, code pages, Unicode, platforms,
clean-room rules and license -- and may share libraries: PDS simulation,
code page conversion, record I/O and the execution services are candidates
in section 4.1.  A shared package may be written with one caller ready:
the mantra is "plan ahead".

The code so far is three shared packages, each with its tests and its entry
in the inventory, written in the order the specifications call for:

| Package | What it is | Built by |
|---------|------------|----------|
| [codepage](codepage/README.md) | the code page service: one table loaded by name, no default page, no substitution | `make codepage` |
| [recordio](recordio/src/record_io.ads) | record I/O: a member's octets as records (RECFM, LRECL), through the code page service | `make recordio` |
| [lines](lines/REQUIREMENTS.md) | the shared line sequence: insert, delete, replace, append over ordered lines, for the editors' workspace and DCF's | `make lines` |
| [pds](pds/REQUIREMENTS.md) | the simulated partitioned data set: members, statistics, numbering, generations, space | `make pds` |

`make test` runs every suite (ooRexx only; the Ada parts report as skipped
where GNAT is absent). Two small experiments came first: `ada-test` (speed of
Ada and C++) and `c-api-test` (calling ooRexx from C).

[docs/MANUALS.md](docs/MANUALS.md) lists every reference manual the three
specifications rest on, with its local path and a URL to fetch it from.
[BUILD.md](BUILD.md) says what has to be installed on each platform, what each
target builds, and how a platform's own code is chosen -- a source directory
and a name, decided when the program is built, with nothing conditional above
the operating-system layer.

Scope, priorities and decisions are by Seymour J. Metz (H: Shmuel
שמואל בן לייביש ולאה). Claude (Opus 5.5) drafted the specifications,
starting in part from ChatGPT documents.

Corrections, test documents and manuals are welcome, and so is
clean-room code. Please do not send vendor source code.

How the work is done -- specification first, one change at a time, each
with its test, its documentation and its inventory entry -- is section 8
of [framework.md](framework.md), "The development process: rules for
contributors", with coordination among volunteers in 8.1 and the
documentation conventions in 8.2.

Ports to other platforms are welcome on the terms in
[framework.md](framework.md), "Ports: rules for contributors": the
operating-system layer, not conditionals through the code; the same
behavior or a documented difference; the test suite passing; and, where
there is one, the name of whoever tests it on the platform.

DCF, ISPF and z/OS are IBM products. This work is not connected with IBM
or with the owners of SuperWylbur.

License: MIT.
