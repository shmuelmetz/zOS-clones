/* t-diagnostics.rex -- the diagnostics service: the whole text is kept, and
   the exception message is cut between characters, never through one.
   Written with LLM assistance from Claude (Opus 5), 28 December 2026.

   Needs build/diagnostics/dgtext (make diagnostics). A test that needs a
   build says so and is skipped with a message, never silently. */

repo = path('..', '..')
exe = path(repo, 'build', 'diagnostics', 'dgtext.exe')
if \ .File~new(exe)~exists then do
    exe = path(repo, 'build', 'diagnostics', 'dgtext')
    if \ .File~new(exe)~exists then do
        say 'skip: build/diagnostics/dgtext is not built; run make diagnostics'
        return 0
    end
end

/* GNAT holds 200 characters of an exception message, and a Character here is
   an octet. The whole text is kept whatever its length. The text is built
   inside dgtext, by kind and count: a command line does not carry UTF-8
   intact here, as Windows converts it by the machine's ANSI code page. */
limit = 200

/* A short diagnostic reaches the message unharmed. */
r = report(exe, 'text', 'BLKSIZE=7000 is not a multiple of LRECL=80')
call check 'a short message is not cut', r['MESSAGE-OCTETS'], 42
call check 'and the whole text is the same length', r['WHOLE-OCTETS'], 42
call check 'and it is well-formed', r['MESSAGE-UTF8'], 'well-formed'

/* A long ASCII diagnostic is cut at the limit exactly: no ASCII character
   spans two octets, so nothing has to be given back. */
r = report(exe, 'ascii', 500)
call check 'a long ASCII message is cut at the limit', r['MESSAGE-OCTETS'], limit
call check 'and every octet is a character', r['MESSAGE-CHARACTERS'], limit
call check 'and the whole text keeps all of it', r['WHOLE-OCTETS'], 500
call check 'and it is well-formed', r['MESSAGE-UTF8'], 'well-formed'

/* Member names may hold any Unicode letter (member_names.ads), so a
   diagnostic can be Hebrew. Shin is two octets, so the hundredth letter ends
   exactly at the limit: it is whole and is kept, and the message is the full
   200 octets of 100 letters. */
r = report(exe, 'hebrew', 150)
call check 'a Hebrew message keeps the letter that ends at the limit', ,
     r['MESSAGE-OCTETS'], limit
call check 'and it holds whole letters only', r['MESSAGE-CHARACTERS'], limit % 2
call check 'and it is well-formed UTF-8', r['MESSAGE-UTF8'], 'well-formed'
call check 'and the whole text keeps every letter', r['WHOLE-OCTETS'], 300

/* Three octets to the character: 66 fit in 198 octets and the 67th would end
   at 201, so it is given back entire and the message is short of the limit.
   This is the cut that would have been made through a character. */
r = report(exe, 'han', 100)
call check 'a three-octet message stops at the last whole character', ,
     r['MESSAGE-OCTETS'], 198
call check 'and it holds whole characters only', r['MESSAGE-CHARACTERS'], 66
call check 'and it is well-formed UTF-8', r['MESSAGE-UTF8'], 'well-formed'
call check 'and the whole text keeps every character', r['WHOLE-OCTETS'], 300

return 0

/* Run dgtext and return its report as a directory keyed on the first word of
   each line. */
::routine report
  use strict arg exe, kind, what
  out = .Directory~new
  cmd = '"' || exe || '" ' || kind || ' "' || what || '"'
  address system cmd with output stem lines.
  do i = 1 to lines.0
      parse var lines.i key rest
      out[key~upper] = strip(rest)
  end
  return out

::requires '../testlib.cls'
::requires 'rexxutil' library
