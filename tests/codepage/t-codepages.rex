/* t-codepages.rex -- the code page service, through its first caller.
   Written with LLM assistance from Claude (Opus 5), 27 December 2026.

   Needs build/codepage/cpconv (make codepage). A test that needs a build
   says so and is skipped with a message, never silently. */

repo = path('..', '..')
exe = path(repo, 'build', 'codepage', 'cpconv.exe')
if \ .File~new(exe)~exists then do
    exe = path(repo, 'build', 'codepage', 'cpconv')
    if \ .File~new(exe)~exists then do
        say 'skip: build/codepage/cpconv is not built; run make codepage'
        return 0
    end
end
tables = path(repo, 'codepage', 'tables')

/* Latin-1 and Latin-9 differ in exactly eight positions, the euro among
   them (framework.md section 2). */
one = show(exe, '8859-1', tables); nine = show(exe, '8859-15', tables)
differ = 0
euro = 0
do b over one~allIndexes
    if one[b] \== nine[b] then do
        differ = differ + 1
        if nine[b] == '20AC' then euro = 1
    end
end
call check 'Latin-1 and Latin-9 differ in eight positions', differ, 8
call check 'the euro is one of them', euro, 1
call check 'the euro sits at A4 in Latin-9', nine['A4'], '20AC'
call check 'A4 is the currency sign in Latin-1', one['A4'], '00A4'

/* A page with undefined octets reports them as undefined, not as a
   substitute character. */
hebrew = show(exe, '8859-8', tables)
undef = 0
do b over hebrew~allIndexes
    if hebrew[b] == 'undefined' then undef = undef + 1
end
call check 'ISO 8859-8 leaves 36 octets undefined', undef, 36

/* Round trip: every octet of a file through EBCDIC 037 to Latin-1 and back
   must come out octet for octet (section 2: an unchanged file is written back
   unchanged). */
src = 'rt-src.bin'; mid = 'rt-mid.bin'; back = 'rt-back.bin'
s = .Stream~new(src)
s~open('write replace')
do b = 0 to 255
    s~charout(d2c(b))
end
s~close
call runTool exe '--convert 037 8859-1' tables src mid
call runTool exe '--convert 8859-1 037' tables mid back
call check 'a 256-octet file round trips through 037 and Latin-1 unchanged',,
    octetsOf(src), octetsOf(back)

/* EBCDIC 037 and 1047 differ in six positions, and the brackets are the
   reason section 2 says the wrong choice damages source code with no error
   message. The 1047 table comes from ICU's ibm-1047_P100-1995, made by IBM
   from 34B00417.RPMAP100. */
p037 = show(exe, '037', tables); p1047 = show(exe, '1047', tables)
differ = 0
do b over p037~allIndexes
    if p037[b] \== p1047[b] then differ = differ + 1
end
call check '037 and 1047 differ in six positions', differ, 6
call check 'left bracket is BA in 037', p037['BA'], '005B'
call check 'left bracket is AD in 1047', p1047['AD'], '005B'
call check 'right bracket is BB in 037', p037['BB'], '005D'
call check 'right bracket is BD in 1047', p1047['BD'], '005D'
call check 'AD is eth in 037, not a bracket', p037['AD'], '00DD'

/* A table that is not there is an error naming the page, never a silent
   default (section 2: never guess silently). */
out = .array~new
address system exe '--show 9999' tables with output using (out) error using (out)
rc_show = rc
said = ''
do line over out
    said = said line
end
call check 'a missing table fails', rc_show \= 0, 1
call check 'and names the page', pos('9999', said) > 0, 1

call SysFileDelete src; call SysFileDelete mid; call SysFileDelete back
return 0

show: procedure
    use strict arg exe, page, tables
    o = .array~new
    address system exe '--show' page tables with output using (o) error using (o)
    if rc \= 0 then say 'FAIL --show' page 'failed with rc' rc
    d = .directory~new
    do line over o
        parse var line b cp
        if b \== '' then d[b] = cp
    end
    return d

runTool: procedure
    parse arg cmd
    o = .array~new
    address system cmd with output using (o) error using (o)
    if rc \= 0 then do
        say 'FAIL the tool failed:' cmd
        do line over o
            say '     ' line
        end
    end
    return rc

octetsOf: procedure
    use strict arg name
    s = .Stream~new(name)
    s~open('read')
    data = s~charin(1, s~chars)
    s~close
    return c2x(data)

::requires '../testlib.cls'
::requires 'rexxutil' library
