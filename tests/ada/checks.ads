--  checks.ads -- assertions for a test program written in the language of
--  the thing it tests.
--
--  Shmuel, 30 December 2026: "corollary to Rube Goldberg: test harnesses
--  should use methods and routines, not host commands." Every suite in this
--  repository drove a built command through the shell and read its output
--  back, which put a process, an argument list, a code page conversion and a
--  temporary file between a test and the thing it was testing -- and each of
--  those can fail, or pass, for reasons that have nothing to do with the
--  code. The worst of it had the test encode Hebrew as hex octets because a
--  Windows command line converts what it carries.
--
--  A test calls the routine. These are the assertions it reports with, in the
--  protocol tests/run-tests.rex already reads: a line "ok <what>" or a line
--  "FAIL <what> -- got <x>, wanted <y>", and the runner counts them.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

package Checks is

   procedure Check (What : String; Got, Want : String);
   procedure Check (What : String; Got, Want : Natural);
   procedure Check (What : String; Got, Want : Boolean);

   --  That a call raised the exception it should have, and that what it said
   --  carries a given phrase. The phrase and not the whole text, because a
   --  diagnostic's wording is improved more often than its meaning changes,
   --  and a test that holds the wording is a test that fails for a comma.
   procedure Check_Said (What : String; Text : String; Holds : String);

   --  No assertion of its own: a test says this where a call should have
   --  raised and did not, which is a failure with nothing to compare.
   procedure Failed_To_Raise (What : String);

   function Any_Failed return Boolean;

end Checks;
