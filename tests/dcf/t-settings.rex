#!/usr/bin/env rexx
/* t-settings.rex -- the pscript command's own interface: which word is an
   option and which is the document, where a diagnostic goes, and the exit
   status.

   What a setting means, which channel beats which, what an options file may
   say and what each refusal reads -- all of that is Dcf_Settings', and is
   tested by dcf/tests/t_settings.adb, which calls it. A test that went
   through the command for those answers failed twice for reasons that had
   nothing to do with settings: once on a line end it compared with a number,
   once on a message whose wording was improved (framework.md section 8, rule
   13).

   What is left here needs a process, because the process is the subject: a
   command line is split by a shell before the program sees it, the message
   channel has to be established before the option it reports on is
   interpreted, and an exit status is something a caller reads.

   Needs build/dcf/pscript (make dcf); skipped with a message, never
   silently, where it is not built.

   Written by Claude (Opus 5) for the zOS-clones project, 29 December 2026,
   and cut back to the command's own interface on 30 December.
   License: MIT, with the repository. */

parse source . . myself
suite = .File~new(myself)~parentFile~absolutePath
root  = .File~new(suite)~parentFile~parentFile~absolutePath
sep   = .File~separator
exe   = root || sep || 'build' || sep || 'dcf' || sep || 'pscript'
if sep == '\' then exe = exe || '.exe'

if \ .File~new(exe)~exists then do
    say 'skip: build/dcf/pscript is not built; run make dcf'
    exit 0
end

work = value('TEMP',, 'ENVIRONMENT') || sep || 'zos-clones-pscript-test'
call SysMkDir work

/* An option, and the document. A word with no "=" that names no option is
   the operand; a misspelt option is refused rather than taken for a
   document, because a document called "devcie=1403" is not what anybody
   meant. */
call check 'an unknown option is refused and not taken for a document',,
    pos('is not an option of this command', run(exe, 'devcie=1403')) > 0, 1
call check 'a plain name is an option with the value yes',,
    pos('quiet=yes, from the command line', run(exe, '--show-settings quiet')) > 0, 1

/* The defaults, as the command prints them: --options is what a user reads
   when a run behaved as nobody asked. */
defaults = run(exe, '--options')
call check 'the defaults are printed one to a line',,
    pos('passes = 1', defaults) > 0, 1
call check 'the device default follows the platform the program was built for',,
    pos('device = ' || defaultDevice(), defaults) > 0, 1

/* Rule 0e: the formatter is not written, so a document named is told so
   plainly, as a message with an identifier, and the exit status is 3 -- the
   program could not do what it was asked. */
asked = run(exe, 'book.script')
call check 'a document is not silently not formatted',,
    pos('nothing was formatted', asked) > 0, 1
call check 'and it is said as a message, with an identifier',,
    pos('PSC009T', asked) > 0, 1
call check 'the exit status is the one section 7 gives', lastRc, 3

/* The message channel is established before any other setting is
   interpreted -- the original's own rule, for its stated reason: a complaint
   about option two has nowhere to go if option five says where messages
   live. So a refusal of the first option reaches a file named by the
   second. */
logged = work || sep || 'run.log'
call run exe, 'format=postscript messages="'logged'"'
call check 'messages go where messages= says, even for an earlier option',,
    pos('PSC001S', charIn(logged, 1, 4000)) > 0, 1
call stream logged, 'c', 'close'
call check 'and a refused option exits 2, not formatted', lastRc, 2

call cleanUp work
exit 0

/* ------------------------------------------------------------------ */

check: procedure expose failed
    use strict arg what, got, want
    if got == want then do
        say 'ok' what
        return
    end
    say 'FAIL' what '-- got' got', wanted' want
    failed = 1
    return

/* The command's output and its exit status, which is half of what is being
   tested here. */
run: procedure expose lastRc
    use strict arg program, arguments = ''
    out = SysTempFileName(value('TEMP',, 'ENVIRONMENT') || .File~separator || 'psc?????.out')
    address system '"'program'"' arguments '>"'out'" 2>&1'
    lastRc = rc
    text = ''
    stream = .stream~new(out)
    stream~open('read')
    do line over stream~arrayIn
        text = text || line || '0a'x
    end
    stream~close
    call SysFileDelete out
    return text

/* The default device is the platform's: text on Linux, macOS and BSD,
   text-crlf on Windows (script-command.md section 5). The test asks the
   same question the program's operating-system body answers, rather than
   holding one platform's answer. */
defaultDevice: procedure
    if .File~separator == '\' then return 'text-crlf'
    return 'text'

cleanUp: procedure
    use strict arg dir
    if \ .File~new(dir)~exists then return
    call SysFileTree dir || .File~separator || '*', 'junk.', 'FOS'
    do i = 1 to junk.0
        call SysFileDelete junk.i
    end
    call SysRmDir dir
    return
