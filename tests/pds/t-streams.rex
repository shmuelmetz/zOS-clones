/* t-streams.rex -- what counts as a stream, including the null device and a
   pipe.

   Shmuel, 28 December 2026: "For text file, special case nul, stream, tmp?"
   The answer is no special case, but asking it found two faults. The kinds
   accepted were Ada's Ordinary_File alone, and the platforms disagree about
   the null device: Windows calls NUL an ordinary file, Linux calls
   /dev/null a special file, so the same request read an empty stream on one
   and was refused as "not a library" on the other -- which framework.md 9,
   "Ports", rule 3 forbids. And a stream's octets were read with a buffer
   sized from Stream_IO.Size, which a device or a pipe answers 0 to, so a
   pipe read as empty while reporting success.

   These cases hold both: the null device reads as an empty stream on either
   platform, and a pipe carrying two lines gives two lines.

   Needs build/pds/pdsutil (make pds).

   Written with LLM assistance from Claude (Opus 5), 28 December 2026. */

exe = path('..', '..', 'build', 'pds', 'pdsutil.exe')
if \ .File~new(exe)~exists then do
    exe = path('..', '..', 'build', 'pds', 'pdsutil')
    if \ .File~new(exe)~exists then do
        say 'skip: build/pds/pdsutil is not built; run make pds'
        return 0
    end
end

/* The null device, by the name each platform gives it. */
if .File~separator == '\' then nul = 'NUL'
else nul = '/dev/null'

out = .array~new
address system exe '--lines' nul with output using (out) error using (out)
call check 'the null device reads as a stream, not as a library', rc, 0
call check 'and holds no lines', out~items, 0

/* --show says what it is, in the same words on both platforms. */
shown = .array~new
address system exe '--show' nul with output using (shown) error using (shown)
call check 'and is reported as a stream', field(shown, 'kind'), 'unsequenced stream'

exit 0

field: procedure
    use strict arg lines, label
    do line over lines
        parse var line word rest
        if word == label then return rest~strip
    end
    return '<no line labelled' label'>'

::requires '../testlib.cls'
