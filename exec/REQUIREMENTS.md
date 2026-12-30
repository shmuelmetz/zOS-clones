# Execution services: the host command, with captured output

The command half of `framework.md` section 4.3. A user of ISPF's option 6, or
of its TSO and TSOCMD commands, types a command of the system the program is
running on; it runs, and its output comes back into the session, scrollable,
searchable and readable by a macro.

This document is the **specification**, with the design questions it raises set
out for decision. No code yet: section 8 rule 1 puts the specification first,
and four of the questions below are not mine to settle.

## Whose decisions these are

> Generalize option 6 and the TSO command to the host environment, with
> capture of output

(Shmuel, 27 December 2026.) And for the mechanism:

> Command output is captured with ooRexx's `ADDRESS ... WITH`, which is better
> than OUTTRAP

(16 December 2026.) Submission is a **different** service and off the critical
path (27 December 2026): a job sent to Hercules or spawned as a process is
section 4.3's first requirement, and nothing here waits on it or serves it.

Two callers: ISPF (`ispf/ispf.md`, option 6 and the TSO/TSOCMD commands, in
phase 2) and Wylbur (`wylbur/wylbur.md` -- "The host-command side is ISPF's
option 6 service"). So it is a shared package from the start, with two callers
ready, as `framework.md` section 4.1 asks.

## What it must do

1. **Run a command of the host system**: a shell command on Linux, macOS, BSD
   and ArcaOS, a cmd or PowerShell command on Windows (`ispf/ispf.md`, "Option
   6"). What the user types is the host's own syntax; nothing here parses it
   or translates it between systems.
2. **Capture its output** and hand it back as lines, for the Session Manager
   log and for a macro.
3. **Report how it ended**, so that a caller can act on it and a macro can
   test it.
4. **Let a running command be interrupted** (`ispf/ispf.md`, "Option 6": the
   Session Manager functions include "interrupt a running command").
5. **Be reached from Rexx as `ADDRESS ... WITH`**, which is the capture
   mechanism the project has already chosen, so a macro reads the lines
   without OUTTRAP.
6. **Keep nothing of the terminal.** ISPF's own screen belongs to ISPF; a host
   command does not get to write on it (see question 4).

## What it is not

* Not job submission. Not a spool display of any kind (`ispf/ispf.md` section
  10 puts that out of scope).
* Not a shell. It does not interpret pipes, redirection or quoting: it hands
  the command line to the host's own interpreter, which is what makes `grep`,
  `make` and `git` reachable with their own syntax intact.
* Not TSO/E. ALLOC, OUTTRAP, LISTDSI and SYSDSN are outside ISPF's scope
  already; what comes back here is the host's output, not a TSO return.

## The four questions, and what each would cost

`ispf/ispf.md` lists these as "settled with it", and they are not settled.
Each is recorded with at least two candidates, one of them derived from the
specification alone, and none is ranked -- `framework.md` section 8, rule 0g.

### 1. How the host environment is named

The TSO and TSOCMD commands keep their names for compatibility, and a neutral
name is wanted for the same service (`ispf/ispf.md`). What the neutral name is,
is Shmuel's.

| Candidate | What it says | Cost |
|---|---|---|
| `HOST` | The environment is the host system, whatever it is. Matches `ADDRESS` conventions and reads the same on every platform | One more word reserved in the command table; a user who types HOST on a real TSO gets nothing, so an exec written here is not portable backwards |
| `CMD` | Short, and what the panel's own field has always been for | Means cmd.exe to a Windows reader, which is one of the four hosts and not the others |
| `SHELL` | Says what it reaches on the POSIX platforms | Wrong on Windows, where nothing is a shell in that sense, and wrong on ArcaOS where it is a command processor |
| The ooRexx name `ADDRESS SYSTEM` or `ADDRESS CMD`, borrowed outright | A Rexx programmer already knows it; the capture mechanism is ooRexx's anyway | Binds the user interface to the implementation language; if the macro language ever changes, the user-visible word goes with it |

The derived-from-specification candidate is `HOST`: the specification says "the
host environment" four times and never names a shell.

### 2. What the return code is

| Candidate | What it says | Cost |
|---|---|---|
| **The process's own exit status**, and a signal or an abend reported as what it was, not as a number | What the thing IS: a host command ends how the host says it ended. A caller that wants the shell's convention gets it, since a shell reports its child's status itself | The caller must be able to tell "exited 9" from "killed by signal 9", so the answer is not one integer. ISPF's own `&LASTCC` is an integer, so a second datum has to go somewhere |
| **An integer, with a signal mapped to 128 + N** as bash reports it | One datum, and `&LASTCC` takes it unchanged | It is a shell's convention, not a fact about the process, and it is wrong on Windows, which has no signals and whose exit codes run to 32 bits. A process that genuinely exits 137 is indistinguishable from one killed by signal 9 |
| **Zero or not zero**, with the detail only in the log | Nothing to get wrong | Throws away what a macro needs; a make that returns 2 is different from one that returns 1 |

This one has a right answer from what the thing is, and the open part is only
where the second datum goes in a dialog variable.

### 3. Where standard error goes

| Candidate | What it says | Cost |
|---|---|---|
| **Interleaved with standard output**, in the order the host produced it | What a terminal shows, and what the user typing the command expects to see. One log, one order | The two streams are separately buffered, so "the order the host produced it" is approximate: a C program's buffered stdout can arrive after an unbuffered stderr written earlier. The log would be showing an order that is real but not the program's intent |
| **Kept apart**, two sequences, the log showing both and a macro asking for either | A macro that wants the error text gets it without parsing; a diagnostic is a diagnostic | The user sees an order that no terminal would have shown, and a command whose prompts go to stderr reads oddly |
| **Interleaved in the log, available apart to a macro** | Both of the above where each is wanted | Two representations of one run, and the service must then say which is authoritative -- the one that cost the first candidate its accuracy |

### 4. What happens to a command that reads from the terminal

ISPF's screen is ISPF's. A command that wants to read from the user has no
terminal to read from, and this is the question of what it gets.

| Candidate | What it says | Cost |
|---|---|---|
| **End of file at once** | The POSIX answer to a closed input, and most tools handle it: `cat` ends, `grep` reads nothing, `make` carries on | A tool that prompts and then acts on an empty answer may do something unintended; `rm -i` reading EOF is the example to think about |
| **Refused before it runs**, where the command is known to read | Nothing surprising happens | Nothing can know. "Does this command read from the terminal" is not answerable from a command line, and guessing from a list of names is magic of the kind the sequence-number rule already threw out |
| **A real terminal, given to the command**, the session suspended while it runs | Interactive tools work, which is what a user reaching for `git rebase -i` wants | ISPF owns the screen; handing it over and taking it back is a full-screen state problem, and on Windows there is no pty at all. This is the expensive one, and it is the one that makes the environment genuinely usable |
| **End of file, and a command that asks for a terminal is told to run in a terminal** | The cheap answer, with the failure named rather than silent | Needs the host to tell us the command asked, which it does not always do |

## Tests

An Ada suite calling the package (`framework.md` section 8, rule 13), with the
process boundary itself as the subject in the cases where it must be: running
a command *is* a process boundary, so a test that runs one is testing the
thing, not routing around it. What a test must not do is check this service by
running a command that runs another command.

Each platform's own layer is tested on that platform, and a platform's result
stands only where it ran: that a command's output came back on Linux says
nothing about what Windows does with the same command.
