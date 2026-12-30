--  device_default.ads -- which device description is used when the command
--  names none.
--
--  Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
--  (Shmuel), 29 December 2026. License: MIT, with the repository.
--
--  WHY THIS IS A PLATFORM BODY. A description defaults nothing: it states
--  every field its class requires, and text is nl = lf while text-crlf is
--  nl = crlf (dcf/devices/). What may follow the platform is the choice
--  between them when the user names no device at all, and Shmuel asked for
--  that on 29 December 2026: "make default platform dependent". A file
--  written for whoever is sitting at the machine should end its lines the
--  way that machine's files do, without their having to say so.
--
--  It is a body per operating system and no conditional above it
--  (framework.md 5.1). The default of dcf/devices.gpr is posix, which is the
--  order this project works in: Linux, macOS, Windows, BSD.
--
--  WHAT IT DOES NOT DECIDE. Naming a device overrides it, and formatting for
--  somewhere else is exactly that case: a document formatted on Windows for
--  a Linux reader is device=text and comes out with line feeds. Nothing else
--  in the program asks what platform it is on, and nothing reads this but
--  the command when no device was named.

package Device_Default is

   --  The name of the description used when none is named.
   function Name return String;

   --  The platform this body is for, for a diagnostic that has to say which
   --  default it took and why.
   function Platform return String;

end Device_Default;
