# Framework for PC implementation of mainframe software

Draft by Claude (Opus 5.5), 13 December 2026. Sections 1 to 4 follow Shmuel
Metz's outline. They are the shared constraints for all three projects. Items
marked **Decide** are still open.

## 1. Choice of languages

### 1.1 Implementation

| Part | Recommendation | Why |
|---|---|---|
| Performance critical: editor buffer, find and change, formatter, code page conversion | Ada (GNAT), with a C interface | Working assumption (Shmuel, 14 December 2026). Its checks catch column and length errors early; ooRexx's native interface is C and C++, and Ada can call C and be called from C |
| Small load: utilities, dialogs, configuration, builds, tests | ooRexx | Shmuel's preferred scripting language, and users can change it |
| Panels, messages, skeletons, tables | Data files | Not program code |

**Alternatives for the performance-critical part** (checked 13 December 2026):

| Language | Assessment |
|---|---|
| Ada (GNAT) | **Assumed.** Viable on all four platforms. Free, part of GCC, and its run-time license lets us choose our own. Ranges, strict types and tasking suit records and columns. It can call C and be called from C, so Rexx is reachable, but through declarations we write. Fewer contributors know it |
| PL/I (Iron Spring 1.4.1) | Not viable as the main language. Linux and OS/2 only, and 32-bit, so it can't load the 64-bit ooRexx in the same program. Closed source, so we couldn't port it. Programs built with it may be distributed under any terms |
| PL/I (Rocket Open PL/I) | Commercial. Documented for Windows and Linux; no macOS or BSD found |
| C++ | The alternative if Ada proves unsuitable |
| Rust | Safer with memory than C++; calls to Rexx go through a C interface |

**Calling ooRexx without C++** (tested 14 December 2026). ooRexx's native interface
(`oorexxapi.h`) is a set of structures holding tables of function pointers; the C++
member functions in it are only conveniences. A routine written in plain C, built with
GCC 16.2 as a DLL, ran under ooRexx 5.2. One trap: in C the header declares the
context types as pointers, so `RexxCallContext *` comes out as a pointer to a pointer,
while the interpreter passes a pointer to the structure; the C code has to cast. Ada
won't use the header at all: it declares the same records and function tables with
`Interfaces.C`, or calls a thin C layer. Source: [c-api-test](c-api-test/).

**Quality of GNAT's code.** GNAT uses the same GCC optimizer and code generator as
C++. A small test on 100,000 80-byte records (GCC 16.2, x86-64, on a shared public
server, best of three runs, seconds for 60 passes):

| Test | C++ -O3 | Ada -O3, checks on | Ada -O3, checks off |
|---|---|---|---|
| Find a string in columns 1-72 | 0.33 | 0.32 | 0.31 |
| Translate through a 256-byte table | 0.18 | 0.17 | 0.18 |

The server is noisy: some runs took two to four times as long. It shows no
penalty for Ada in simple loops, and says nothing about strings, memory
allocation or the rest of the run-time library. Source: [ada-test](ada-test/).

**Rule (decided):** never turn off array and string bounds checking, in test or
release builds.

- *Ada:* no `-gnatp`, and no `pragma Suppress` of index, length or range
  checks. The build fails if either appears. Data passed to or from C
  has no bounds, so check its length where it enters and leaves.
- *C++:* plain arrays and pointers are never checked, so they are not used for
  data. Use checked containers and build with the library's hardening on.

**Preference (Shmuel):** PL/I, if there is ever an open 64-bit compiler for
AMD/Intel that supports the full language. None is known now.

**Assume Ada** (Shmuel, 14 December 2026). Its checks catch column and length
errors early, which matters more when much of the code is AI-written. The language
has evolved since 1983, and the code exploits the features added since then that
have become stable (Shmuel, 25 December 2026):

- *Use:* modular types, child packages and Interfaces.C (Ada 95); the standard
  containers (2005); preconditions, postconditions and subtype predicates (2012);
  controlled types for resource ownership, so a file handle or a library lock is
  released on an exception.
- *Polymorphism and overloading are wanted.* Dispatch where the variation is
  open-ended -- a member backed by a legacy library or by a Unix file, a code page
  converter per encoding, a display device -- using Ada 2005 interfaces. Overload,
  operators included, where it makes the code read as the problem does: a length is
  not an index, and a sequence number is neither. Distinct types for a code point
  count, a cluster column and an octet offset let one name per operation serve all
  three, and the compiler then refuses the confusions section 3 is about.
- *Two facts, not prohibitions:* a tagged type does not cross to C, so anything
  passed to or from ooRexx is a plain record whatever the Ada side holds; and
  dispatching is an indirect call, so in an inner loop that profiling shows to
  matter, a static call may be needed. Measure before assuming either.
- *Avoid unless there is a stated reason:* clever generics, which make review and
  diagnosis harder; and Ada 2022 features, until GNAT support is even across the
  four platforms.

### 1.2 Macros

**Decided:** the Rexx macro interface applies only to ISPF; see
[ispf.md](ispf/ispf.md), section 8. DCF has its own macros, and Wylbur its own command
language.

## 2. Codepage issues

- Keep the code page with each file or library, not as one global setting.
- Never guess silently. If the code page is unknown, say so and ask.
- EBCDIC 037 and 1047 differ in the brackets and a few other characters. The
  wrong choice damages source code without any error message.
- Hebrew: EBCDIC 424 and 803; PC 862, ISO 8859-8 and Windows 1255.
- Double-byte text: shift-out and shift-in take up columns.
- Line ends: LF, CR LF and EBCDIC NEL, and record files with no line-end
  character at all.
- An unchanged file must be written back byte for byte, including bytes the
  code page doesn't define.

## 3. Unicode issues

- **Columns, characters and bytes.** RECFM=FB, column bounds, sequence fields
  and block operations assume these are the same. In UTF-8 they are not, so the
  documentation of each command must say which it uses: commands count code
  points, column numbers count grapheme clusters, and octets are the storage
  layer's business, never a command's unit.
- **Record length.** Where a record length applies, it is a hard limit in code
  points: report an over-length line, never truncate silently. A Unix file
  carries no record length. ISPF grafts one on per edit session -- the Edit Entry
  panel's Record Length field loads a z/OS UNIX file's variable-length records as
  fixed-length and saves the file that way, and refuses to start the session if
  any record is longer (z/OS ISPF Edit and Edit Macros, SC19-3621-70).
- **Combining marks.** Hebrew points and cantillation marks take no column.
- **Bidirectional text.** Store it in logical order and reorder it only for
  display. Block copy over mixed text needs a defined meaning.
- **Normalization.** Never applied without being asked for. Even NFC rewrites
  Hebrew presentation forms and can reorder points.
- **Comparison.** SORT, FIND and case conversion need a stated rule: binary,
  EBCDIC order or Unicode collation.

## 4. Candidates

These are unrelated projects. Each has its own design, code, syntax,
documentation and schedule, and none waits for another.

| Candidate | File |
|---|---|
| DCF and extensions | [document-processor.md](dcf/document-processor.md) |
| ISPF | [ispf.md](ispf/ispf.md) |
| Wylbur | [wylbur.md](wylbur/wylbur.md) |

## 5. Decided since the outline

### 5.1 Platforms

Linux, then macOS, then Windows, then BSD.
ArcaOS is deferred unless and until it has ooRexx 5.3 or an equivalent.

The ooRexx 5.3 beta already has packages for all four. Keep calls to the
operating system in one place from the start.

### 5.2 Clean-room implementation

- *Specification:* written from published manuals and observed behavior, in
  our own words, with the manual and page for each item.
- *Implementation:* written from the specification alone. Whoever writes the
  code for a part must not have seen the original's source for that part. An
  AI session that writes code gets only the specification.
- *Questions* go back to the specification in writing, and are kept.
- No vendor source, macros, panels, messages or help text, in the code or in
  the specification. Command and service names are kept for compatibility.
- *Record* who worked on which side of each part, and what they had seen.
- *Limit:* what an AI was trained on can't be known, so a new session is not
  proof of a clean room. Compare suspicious code with published source, and
  get legal advice before relying on this.

## 6. Other rules

1. **License: MIT (decided).** No GPL
   code goes into these projects, and nothing under GPL version 3 is used in them:
   "GPL3 delenda est". Compilers are the exception (decided): use the available
   toolchain. GCC and GNAT are under GPL 3, but their run-time exception leaves the
   programs they build free of it.
2. **Inventory before code.** For each facility, record its behavior, its
   interface, the manual and page, and whether ours is the same, different or
   omitted.
3. **Document every difference.**
4. **All code is reviewed (decided),** whether written by hand or by an AI.
   Volunteers are welcome to write code by hand. AI-written code is marked as
   such and checked against more than tests the same AI wrote.
