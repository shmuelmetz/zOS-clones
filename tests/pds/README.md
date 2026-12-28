# tests/pds -- the simulated partitioned data set

`t-library.rex` drives the `Libraries` package through `pdsutil`, built by
`make pds`. A test that needs the build says so and is skipped with a
message, never silently.

What it holds the package to, from framework.md section 4.1:

- a directory with no entry file is a library, and its files are members;
- a member with no statistics is not an error, and its fields read *unknown*,
  never zero;
- statistics written through `--set` survive a rewrite of the entry file, and
  a field never set stays unknown;
- members are matched caselessly, and the spelling the library holds is the
  one reported, not the one typed;
- a code page is marked *recorded* or *default*, so a later correction knows
  which it is correcting;
- a member that is not there, and an entry file that cannot be understood,
  fail with a message naming the member, or the line number and the text that
  was wrong.
