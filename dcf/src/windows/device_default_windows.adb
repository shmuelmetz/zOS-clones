--  device_default_windows.adb -- the default device on Windows.
--
--  A file there ends a line with CR LF, so the default is text-crlf: someone
--  formatting a document on the machine they will read it on should not have
--  to name a device to get the line ending their own editors write.
--
--  Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
--  (Shmuel), 29 December 2026. License: MIT, with the repository.

package body Device_Default is

   function Name return String is ("text-crlf");

   function Platform return String is ("windows");

end Device_Default;
