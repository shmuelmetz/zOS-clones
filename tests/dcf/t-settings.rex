#!/usr/bin/env rexx
/* t-settings.rex -- the PSCRIPT command's settings: the four channels of
   dcf/script-command.md section 4, the options of section 5, the library
   chains of section 2, and what each refuses.

   The point of nearly every assertion here is provenance. A run that
   behaves as nobody asked is usually a variable set in a profile two years
   ago, so every setting says which channel set it and, where that channel
   is the environment, which variable.

   Written by Claude (Opus 5) for the zOS-clones project, 29 December 2026. */

parse source . . myself
suite = .File~new(myself)~parentFile~absolutePath
root  = .File~new(suite)~parentFile~parentFile~absolutePath
sep   = .File~separator
exe   = root || sep || 'build' || sep || 'dcf' || sep || 'pscript'
if sep == '\' then exe = exe || '.exe'

if \ .File~new(exe)~exists then do
    say 'skip: pscript is not built (make dcf)'
    exit 0
end

work = value('TEMP',, 'ENVIRONMENT') || sep || 'zos-clones-settings-test'
call SysMkDir work

/* The defaults of section 5, which --options prints. They are documented
   per option and so they are testable: a default changed without the
   specification changing is a bug, and this is what catches it. */
defaults = run(exe, '--options')
call check 'the device default follows the platform',,
    pos('device = ' || defaultDevice(), defaults) > 0, 1
call check 'passes defaults to one', pos('passes = 1', defaults) > 0, 1
call check 'the original''s own maximum is the passes limit',,
    pos('passes-limit = 4', defaults) > 0, 1
call check 'syscmd is off', pos('syscmd = no', defaults) > 0, 1
call check 'redirect is off', pos('redirect = no', defaults) > 0, 1
call check 'the imbed depth is the original''s', pos('imbed-depth = 8', defaults) > 0, 1

/* The command line is the last channel, and within a channel the last value
   given wins -- the original's own rule for its mutually exclusive options:
   "no error results, although one option can cancel the effect of
   another". */
shown = run(exe, '--show-settings passes=2 passes=3')
call check 'the last value in a channel wins', pos('passes=3, from the command line', shown) > 0, 1

/* Every setting carries the channel that set it, and where that channel is
   the environment it carries the variable, not the word "environment": a
   user told "from the environment" has to go looking. */
call value 'ZOSCLONES_PSCRIPT_DEVICE', '1403', 'ENVIRONMENT'
bound = run(exe, '--show-settings')
call check 'a bound setting names its variable',,
    pos('device=1403, from ZOSCLONES_PSCRIPT_DEVICE', bound) > 0, 1
over = run(exe, '--show-settings device=letter')
call check 'the command line overrides what was bound',,
    pos('device=letter, from the command line', over) > 0, 1
call value 'ZOSCLONES_PSCRIPT_DEVICE', '', 'ENVIRONMENT'

/* A chain is the option repeated, one library each, in the order searched.
   There is no separator character (section 5, decided 29 Dec 2026). */
chained = run(exe, '--show-settings libraries.macros=one libraries.macros=two')
call check 'a chain is the option repeated', pos('MACROS chain: one two', chained) > 0, 1
call check 'the chain reads in the order given',,
    pos('two one', chained), 0

/* A role with nothing bound to it has an empty chain rather than no
   existence, and an unset one is reported as nothing -- not as a stream,
   which is what the first draft of the report said of every empty value. */
call check 'an empty chain is nothing, not a stream',,
    pos('libraries.devices=(nothing)', chained) > 0, 1
call check 'the message sink''s default is the standard stream',,
    pos('messages=(standard error)', chained) > 0, 1

/* An options file: additive, may name another, and the command line still
   wins over it. */
call writeLines work || sep || 'site.opt',,
    '# a shop options file',,
    'passes=2',,
    'format=markdown   # the renderer',,
    'options=' || work || sep || 'more.opt'
call writeLines work || sep || 'more.opt', 'device=1403', '@shop=mvs'
filed = run(exe, '--show-settings "options=' || work || sep || 'site.opt" format=pdf')
call check 'an options file sets options', pos('passes=2, from an options file', filed) > 0, 1
call check 'a comment is not a value', pos('format=markdown', filed), 0
call check 'an options file may name another', pos('device=1403, from an options file', filed) > 0, 1
call check 'the command line wins over an options file',,
    pos('format=pdf, from the command line', filed) > 0, 1

/* A cycle is refused, naming the files, and that it names them is the whole
   value of the check: without it the run reads until it is out of stack. */
call writeLines work || sep || 'a.opt', 'options=' || work || sep || 'b.opt'
call writeLines work || sep || 'b.opt', 'options=' || work || sep || 'a.opt'
cycle = run(exe, '"options=' || work || sep || 'a.opt"')
call check 'a cycle of options files is refused', pos('reads itself', cycle) > 0, 1
call check 'the cycle names every file in it',,
    pos('a.opt -> ' || work || sep || 'b.opt', cycle) > 0, 1

/* What the command refuses, each naming the option and the channel it came
   from (section 4). */
call check 'an unknown option is refused',,
    pos('is not an option of this command', run(exe, 'devcie=1403')) > 0, 1
call check 'the refusal names the channel',,
    pos('from the command line', run(exe, 'devcie=1403')) > 0, 1
call check 'a value the option does not take is refused',,
    pos('is not a value format takes', run(exe, 'format=postscript')) > 0, 1
call check 'the refusal lists what the option takes',,
    pos('text pdf docbook markdown', run(exe, 'format=postscript')) > 0, 1
call check 'passes takes a count or settle',,
    pos('a whole number or settle', run(exe, 'passes=maybe')) > 0, 1

/* Options the command does not know are not errors where they begin with @:
   that is how a dialect or a shop adds one without a change to this command
   (section 4, and the original's @user-option before it). A system variable
   is the document's name too. */
kept = run(exe, '--show-settings @shop=mvs sysvar.site=gmu')
call check 'an @ option is kept for the document',,
    pos('kept for the document: @shop=mvs', kept) > 0, 1
call check 'a system variable is kept too',,
    pos('kept for the document: sysvar.site=gmu', kept) > 0, 1

/* A plain name is a yes (section 5), and a word that is neither an option
   nor name=value is the document. */
plain = run(exe, '--show-settings quiet index')
call check 'a plain name is a yes', pos('quiet=yes, from the command line', plain) > 0, 1
call check 'a second plain name too', pos('index=yes, from the command line', plain) > 0, 1

/* Rule 0e: a command that cannot do what it was asked changes nothing and
   says so. The formatter is not written, so naming a document is told that
   plainly rather than given an empty file and a zero exit. */
asked = run(exe, 'book.script')
call check 'a document is not silently not formatted',,
    pos('nothing was formatted', asked) > 0, 1
call check 'and it is said as a message, with an identifier',,
    pos('PSC009T', asked) > 0, 1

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
    out = SysTempFileName(value('TEMP',, 'ENVIRONMENT') || .File~separator || 'psc?????.out')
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

/* Not "lines": LINES is a built-in function, and a routine of that name
   would be shadowed by it. */
writeLines: procedure
    file = arg(1)
    stream = .stream~new(file)
    stream~open('write replace')
    do i = 2 to arg()
        stream~lineOut(arg(i))
    end
    stream~close
    return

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
