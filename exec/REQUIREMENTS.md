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

   And, from the ruling of 30 December 2026 (question 3 below): **the three
   standard streams are the invoker's.** The command uses the stdin, stdout
   and stderr it is given; this service takes them as parameters, attaches
   nothing of its own, and reports what the host did. Capture, where a caller
   wants it, is that caller handing over a destination.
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

## The four questions

`ispf/ispf.md` lists these as "settled with it". Two are settled now, one by
Shmuel's ruling of 30 December 2026 and one from what the thing is; one turned
out not to be this service's question at all; and one is open, recorded with
candidates and no ranking (`framework.md` section 8, rule 0g).

### 1. How the host environment is named -- OPEN

**The question, plainly.** A user at ISPF's command line types a word and then
a command of the host system. On TSO that word is `TSO` or `TSOCMD`, and both
keep those names here so that existing execs and habits still work
(`ispf/ispf.md`). But neither word is true on a PC -- there is no TSO -- so the
specification asks for a second word, meaning the same service, that a user on
Linux, macOS, BSD, ArcaOS or Windows can type without being told to pretend.
**What that word is, is Shmuel's**: the candidates below are what each choice
would say and cost, not a recommendation.

The same word names the Rexx host environment a macro issues commands to --
`ADDRESS <word> 'grep -n foo file'` -- so one choice settles both the command
line and the macro interface, and they should not differ.

My earlier framing of this was unclear (30 December 2026): it asked "how the
host environment is named" without saying that two names are in play, one kept
for compatibility and one still to be chosen, nor that the word is the Rexx
environment's as well.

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

### 3. Where standard error goes -- ANSWERED

> up to the invoker; the command uses the stdin, stdout and stderr that the
> shell gives it

(Shmuel, 30 December 2026.) **The service does not route the three standard
streams, and it does not own them.** A command gets the stdin, stdout and
stderr it is given, and what they are attached to is settled above this
service, by whoever invokes it -- including by the user's own redirection in
the command line they typed, which goes to the host's interpreter untouched
(see "What it is not").

So the candidate table that stood here is struck out. It asked which of three
routings the service should impose, and the premise was wrong: imposing one
would be this service deciding something that is the invoker's, which is the
same error as a facility that substitutes for an undefined octet instead of
reporting it.

What follows for the two callers:

* **Capture is the invoker handing over destinations**, not the service
  collecting into buffers of its own design. ISPF's option 6 wants the output
  in the Session Manager log, so ISPF supplies what stdout and stderr are
  attached to and gets back what was written there; a macro reading through
  `ADDRESS ... WITH` supplies Rexx's own, which is what that construct is for.
  The service's interface therefore takes the three streams as parameters and
  has no default of its own to argue about.
* **Where they interleave is likewise not ours.** Two streams attached to one
  destination interleave as the host's buffering interleaves them, and that is
  a true report of the run. Two attached to separate destinations do not. The
  service states this and does not improve on it.
* **A stream the invoker does not supply** is the one real question left, and
  it is a narrow one: whether "not supplied" means the invoker's own (the
  program inherits what ISPF or Wylbur was started with) or nothing at all.
  Inheriting is what a shell does and what a reader expects of a command run
  from a program; it is written that way below until somebody says otherwise.

### 4. A command that reads from the terminal -- NOT THIS SERVICE'S

> This is DCF, not ISPF

(Shmuel, 30 December 2026.) The question was asked here about ISPF's option 6
owning the screen, and it does not belong to this service at all. With
question 3 answered it cannot: a command reads the stdin it is given, and what
that is attached to is the invoker's.

Where a program of ours reads from a terminal, the program is **DCF** -- run
from a shell, in a pipeline, with a document arriving on its standard input --
and what it does with a terminal, or with the absence of one, belongs to
`dcf/document-processor.md` and DCF's terminal files (`dcf/design.md` section
1.5, `DSMUTTF*`), not to the service that runs a host command for an editor.
Nothing is recorded here beyond the pointer.

## Tests

An Ada suite calling the package (`framework.md` section 8, rule 13), with the
process boundary itself as the subject in the cases where it must be: running
a command *is* a process boundary, so a test that runs one is testing the
thing, not routing around it. What a test must not do is check this service by
running a command that runs another command.

Each platform's own layer is tested on that platform, and a platform's result
stands only where it ran: that a command's output came back on Linux says
nothing about what Windows does with the same command.
