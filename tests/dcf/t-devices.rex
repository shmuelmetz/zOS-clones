#!/usr/bin/env rexx
/* t-devices.rex -- the devcheck command's own interface: how a chain is
   written on a command line, what the report looks like, and what it says
   when a device is refused.

   What a description may say, what is refused and why, how a chain resolves
   and what the formatter may ask a device -- all of that is the Devices
   package's, and is tested by dcf/tests/t_devices.adb, which calls it
   (framework.md section 8, rule 13).

   What is left here needs a process: a chain on a command line is the option
   repeated, which only a command line has, and a report is read by a user.

   Needs build/dcf/devcheck (make dcf); skipped with a message, never
   silently, where it is not built.

   Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
   (Shmuel), 29 December 2026, and cut back to the command's own interface on
   30 December. License: MIT, with the repository. */

parse source . . myself
suite = .File~new(myself)~parentFile~absolutePath
root  = .File~new(suite)~parentFile~parentFile~absolutePath
sep   = .File~separator
exe   = root || sep || 'build' || sep || 'dcf' || sep || 'devcheck'
if sep == '\' then exe = exe || '.exe'
shipped = root || sep || 'dcf' || sep || 'devices'

if \ .File~new(exe)~exists then do
    say 'skip: build/dcf/devcheck is not built; run make dcf'
    exit 0
end

/* The whole shipped library in one run, which is how a user asks "is
   anything here wrong": every description, and a count. */
all = run(exe, '"'shipped'"')
call check 'every shipped description passes', word(countOf(all), 3), 0
call check 'the count is of descriptions read', word(countOf(all), 1), 10
call check 'a base is reported as a base, not as a device',,
    pos('a base:', all) > 0, 1

/* The default: a build-time choice, so the command prints what the program
   it is part of would take, not what the machine running it is. */
dflt = run(exe, '--default')
call check 'the default device is the platform''s', word(dflt, 1), defaultDevice()

/* Provenance, which is what --show is for: a field's own file, and the whole
   path, since with a chain of two parts there are two files called
   1403.dev. */
show = run(exe, '--show "'shipped'" 1403')
call check 'the chain is printed', pos('1403 -> base-line', show) > 0, 1
call check 'a field names the file it came from', pos('base-line.dev)', show) > 0, 1

/* A chain is the option repeated, one library each, in the order searched:
   there is no separator character, because a colon is a drive letter on
   Windows, a semicolon a shell metacharacter on POSIX and a comma legal in a
   file name everywhere. This is the part of the chain that is the command's:
   the option may be given twice, and --show may come before or after it. */
work = value('TEMP',, 'ENVIRONMENT') || sep || 'zos-clones-devcheck-test'
call cleanUp work
call SysMkDir work
call writeDev work, '1403', 'class = line;like = base-line;lines-inch = 8;' ,
    || 'page-width = 13.2i;page-length = 11i;line-length = 132c;bind = 0i;' ,
    || 'top = 0i;bottom = 0i;left = 0i;right = 0i;direction = ltr;' ,
    || 'reorder = no;code-page = 037;nl = lf;carriage-control = ansi'

chain = run(exe, '--path "'work'" --path "'shipped'" 1403')
call check 'the option may be repeated to build a chain', word(countOf(chain), 1), 1
call check 'a name in a later part is said to be shadowed',,
    pos('shadowed:', chain) > 0, 1
call check 'and that is not a refusal', word(countOf(chain), 3), 0

either = run(exe, '--show --path "'work'" --path "'shipped'" 1403')
call check '--show may come before --path', pos('lines-inch        8', either) > 0, 1

/* An option this command has not got is said so, rather than taken for a
   directory. */
call check 'an unknown option is refused',,
    pos('is not an option', run(exe, '--paths "'shipped'"')) > 0, 1

/* A directory that is not one is reported as that, and not as an empty
   library: "0 descriptions" would send a user looking for the descriptions. */
call check 'a part that is not a directory is reported',,
    pos('is not a directory', run(exe, '"'work || sep || 'nosuch"')) > 0, 1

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

/* The command's closing line: "<n> description(s), <m> refused". */
countOf: procedure
    use strict arg text
    do line over text~makeArray
        if pos('description(s)', line) > 0 then return line~strip
    end
    return '0 description(s), 0 refused'

run: procedure
    use strict arg program, arguments = ''
    out = SysTempFileName(value('TEMP',, 'ENVIRONMENT') || .File~separator || 'dev?????.out')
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

writeDev: procedure
    use strict arg dir, name, fields
    stream = .stream~new(dir || .File~separator || name || '.dev')
    stream~open('write replace')
    do while fields \== ''
        parse var fields one ';' fields
        if one~strip \== '' then stream~lineOut(one~strip)
    end
    stream~close
    return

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
