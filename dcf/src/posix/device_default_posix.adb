--  device_default_posix.adb -- the default device on Linux, macOS and BSD.
--
--  A file there ends a line with X'0A', which is what text states, so the
--  default is text and the shipped description needs no variant for it.
--
--  Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
--  (Shmuel), 29 December 2026. License: MIT, with the repository.

package body Device_Default is

   function Name return String is ("text");

   function Platform return String is ("posix");

end Device_Default;
