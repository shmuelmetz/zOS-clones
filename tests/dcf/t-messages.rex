#!/usr/bin/env rexx
/* t-messages.rex -- what a message carries, what it does to a run, and the
   exit status it ends in: dcf/script-command.md sections 6 and 7.

   Four things the original makes parameters of its MESSAGE option are
   unconditional here, and the first four groups below are those four: the
   identifier, where, the imbed chain, and what was open. The original's
   excuse for withholding them is an 80-column 3270 line, which we do not
   have.

   The driver is build/dcf/msgcheck, which exists because these are rules
   about a sequence of reports and a test must be able to make that sequence
   before the formatter exists.

   Written by Claude (Opus 5) for the zOS-clones project, 29 December 2026. */

parse source . . myself
suite = .File~new(myself)~parentFile~absolutePath
root  = .File~new(suite)~parentFile~parentFile~absolutePath
sep   = .File~separator
exe   = root || sep || 'build' || sep || 'dcf' || sep || 'msgcheck'
psc   = root || sep || 'build' || sep || 'dcf' || sep || 'pscript'
if sep == '\' then do
    exe = exe || '.exe'
    psc = psc || '.exe'
end

if \ .File~new(exe)~exists then do
    say 'skip: msgcheck is not built (make dcf)'
    exit 0
end

work = value('TEMP',, 'ENVIRONMENT') || sep || 'zos-clones-messages-test'
call SysMkDir work

/* The identifier: PSC, a number, and a letter for the severity, as the
   original's own DSMnnnx is formed. Printed always. */
ids = run(exe, 'identifier')
call check 'a warning''s identifier ends in W', pos('PSC001W', ids) > 0, 1
call check 'an error''s ends in E', pos('PSC042E', ids) > 0, 1
call check 'a severe one''s ends in S', pos('PSC007S', ids) > 0, 1
call check 'a terminal one''s ends in T', pos('PSC1234T', ids) > 0, 1
call check 'the number is padded to three', pos('PSC01W', ids), 0

/* Where, what was open, and the line as the user wrote it -- not only what
   it expanded to. */
chain = run(exe, 'chain')
call check 'a message says its source and line', pos('chapter1.script, line 12', chain) > 0, 1
call check 'a column is given where it means something', pos('column 3', chain) > 0, 1
call check 'the line is quoted as written', pos('.xy 3', chain) > 0, 1
call check 'what was open at that line is named', pos('.dl at line 9', chain) > 0, 1

/* The imbed chain, printed when the failing source is not the primary input
   -- the original's TRACE, given when it tells the user something. */
call check 'the imbed chain is printed', pos('Imbedded by: book.script', chain) > 0, 1
call check 'and not where the failure is in the primary input',,
    pos('Imbedded by', run(exe, 'primary')), 0

/* A message is reported once, however many passes meet it: the passes read
   the document from the start each time, and reporting it three times would
   tell a user that something happened three times. A message at another line
   is another message. */
passes = run(exe, 'passes')
call check 'a message met on three passes is reported once',,
    pos('WARNING  2', passes) > 0, 1
call check 'and the same identifier at another line is another message',,
    pos('lines 2', passes) > 0, 1

/* Severity is the message's, not the option's, and continue= decides only
   the one severity where there is a choice (section 6). */
call check 'a warning goes on with continue=no', pos('may continue yes', passes) > 0, 1
call check 'an error goes on with continue=yes',,
    pos('may continue yes', run(exe, 'continue')) > 0, 1
call check 'a severe error stops even with continue=yes',,
    pos('may continue no', run(exe, 'severe')) > 0, 1
call check 'the highest severity is reported', pos('highest SEVERE', run(exe, 'severe')) > 0, 1

/* Exit status, section 7: nothing above a warning is 0, errors with output
   written is 1, not formatted is 2, and the program unable to do what was
   asked is 3. */
call check 'warnings alone exit 0', pos('exit written 0', passes) > 0, 1
call check 'errors with output written exit 1',,
    pos('exit written 1', run(exe, 'continue')) > 0, 1
call check 'nothing written exits 2', pos('exit unwritten 2', passes) > 0, 1

/* The command's own refusals are messages now: they carry an identifier, they
   go where messages= says, and the exit status is the one section 7 gives. */
if .File~new(psc)~exists then do
    refused = run(psc, 'format=postscript')
    call check 'a refused option is a message with an identifier',,
        pos('PSC001S', refused) > 0, 1

    logged = work || sep || 'run.log'
    call run psc, 'messages="'logged'" format=postscript'
    call check 'messages go to the file messages= names',,
        pos('PSC001S', charIn(logged, 1, 4000)) > 0, 1
    call stream logged, 'c', 'close'

    /* Rule 0e: the formatter is not written, so a document is not silently
       not formatted. Terminal, and exit 3: the program could not do what it
       was asked. */
    document = run(psc, 'book.script')
    call check 'a document that cannot be formatted says so',,
        pos('PSC009T', document) > 0, 1

    /* The message channel is settled before any other setting is
       interpreted, so a complaint about another option reaches the file
       even though messages= was written after it on the line. */
    after = work || sep || 'after.log'
    call run psc, 'format=postscript messages="'after'"'
    call check 'messages= is settled before the option it reports on',,
        pos('PSC001S', charIn(after, 1, 4000)) > 0, 1
    call stream after, 'c', 'close'
end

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

run: procedure
    use strict arg program, arguments = ''
    out = SysTempFileName(value('TEMP',, 'ENVIRONMENT') || .File~separator || 'msg?????.out')
    address system '"'program'"' arguments '>"'out'" 2>&1'
    text = ''
    stream = .stream~new(out)
    stream~open('read')
    do line over stream~arrayIn
        text = text || line || '0a'x
    end
    stream~close
    call SysFileDelete out
    return text

cleanUp: procedure
    use strict arg dir
    if \ .File~new(dir)~exists then return
    call SysFileTree dir || .File~separator || '*', 'junk.', 'FOS'
    do i = 1 to junk.0
        call SysFileDelete junk.i
    end
    call SysRmDir dir
    return
