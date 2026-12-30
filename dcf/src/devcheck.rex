#!/usr/bin/env rexx
/* devcheck.rex -- read the device descriptions in a directory and say what
   dcf/device-description.md refuses about them.

   Usage, from any directory:

       rexx <repo>\dcf\src\devcheck.rex <directory> [name ...]
       rexx <repo>\dcf\src\devcheck.rex --show <directory> <name>

   With no name it checks every .dev file in the directory. --show prints one
   description's fields with the file each came from, which is the
   --show-device of the specification's section 2.2.

   Exit status: 0 where nothing is refused, 1 where something is, 2 where the
   command itself was wrong. The work is in devices.cls, so a program that
   wants the answer rather than the report calls deviceCheck directly.

   Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
   (Shmuel), 29 December 2026. License: MIT, with the repository. */

parse arg args
if args = '' then do
  say 'devcheck: a directory of .dev files is wanted'
  say 'usage: devcheck.rex <directory> [name ...]  |  --show <directory> <name>'
  return 2
end

show = 0
word1 = word(args, 1)
if abbrev('--show', word1, 3) then do
  show = 1
  args = subword(args, 2)
end

dir = word(args, 1)
if dir == '' then do
  say 'devcheck: a directory of .dev files is wanted'
  return 2
end
if \.file~new(dir)~isDirectory then do
  say 'devcheck:' dir 'is not a directory'
  return 2
end
dirs = .array~of(dir)
names = .array~new
do i = 2 to words(args)
  names~append(word(args, i))
end

if names~items = 0 then do
  if show = 1 then do
    say 'devcheck: --show wants the name of one description'
    return 2
  end
  call SysFileTree dir || .file~separator || '*.dev', 'found.', 'FO'
  do i = 1 to found.0
    names~append(filespec('Name', found.i)~substr(1, filespec('Name', found.i)~length - 4))
  end
  if names~items = 0 then do
    say 'devcheck: no .dev file in' dir
    return 2
  end
  names = names~sort
end

if show = 1 then do
  do line over deviceShow(names[1], dirs)
    say line
  end
  return 0
end

/* A description that another in this directory is like is being used as a
   base, and a base is partial on purpose (devices.cls, deviceCheck). Naming
   one as your device is still refused, by deviceLoad. */
bases = .directory~new
call SysFileTree dir || .file~separator || '*.dev', 'all.', 'FO'
do i = 1 to all.0
  r = deviceRead(all.i)
  base = r['fields']['like']
  if base \== .nil then bases[base] = 1
end

refused = 0
do name over names
  bad = deviceCheck(name, dirs)
  if bad~items > 0, bases~hasIndex(name) then do
    asBase = deviceCheck(name, dirs, 1)
    if asBase~items = 0 then do
      say 'ok' name '(a base: complete enough for what is built on it, and' -
        'not a device on its own)'
      iterate
    end
    bad = asBase
  end
  if bad~items = 0 then say 'ok' name
  else do
    refused = refused + 1
    say 'REFUSED' name
    do line over bad
      say '   ' line
    end
  end
end
say names~items 'description(s),' refused 'refused'
if refused > 0 then return 1
return 0

::requires 'devices.cls'
