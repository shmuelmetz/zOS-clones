--  Diagnostics -- an exception's whole text, however long.
--
--  WHY THIS EXISTS (Shmuel, 28 December 2026, on being shown a message
--  shortened to fit: "that's a bandage; fix the underlying problem"). An Ada
--  exception message is bounded -- GNAT holds 200 characters -- and anything
--  past that is dropped without a word. Every diagnostic in this project was
--  raised through Ada.Exceptions.Raise_Exception, so every one of them was
--  subject to that cut, and the longer the path in front, the less of the
--  message survived. Worse, the cut lands at the end, which is where the
--  identifying details sit -- the value, the column, the count, the list of
--  what is accepted -- and those are exactly what PERSONAL-RULES.md requires
--  a message to carry. A shorter sentence would have hidden the fault, not
--  fixed it: the next message to grow past 200 would have been cut too.
--
--  So a diagnostic is raised through Fail, which keeps the whole text here
--  and puts as much of it as will fit in the exception message. A caller that
--  knows nothing of this package still gets the beginning from
--  Ada.Exceptions.Exception_Message; one that calls Whole_Text_Of_Last_Diagnostic gets all of it.
--
--  This is shared by every project in the repository, like the code page and
--  record I/O services: diagnostics/src is a source directory of pds.gpr and
--  recio.gpr, so there is one of it and no two copies can drift.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 28 December 2026.

with Ada.Exceptions;

package Diagnostics is

   --  What an exception message holds on this compiler. Text past this is
   --  dropped by the run-time, which is the reason for this package.
   Message_Limit : constant := 200;

   --  Raise Id with Text. The whole of Text is kept for Whole_Text_Of_Last_Diagnostic; the
   --  exception message carries its first Message_Limit characters, so a
   --  handler that reads only Exception_Message loses the tail but not the
   --  beginning.
   procedure Fail (Id : Ada.Exceptions.Exception_Id; Text : String)
   with No_Return;

   --  The whole text of the last Fail, or "" where none has happened since
   --  the last Clear. A handler prints this in place of Exception_Message.
   function Whole_Text_Of_Last_Diagnostic return String;

   --  Forget it, so a later handler cannot print a stale diagnostic. Text_Of
   --  calls this once it has given the text away, so a program that handles
   --  one diagnostic and goes on needs no call of its own; a program that
   --  reads Whole_Text_Of_Last_Diagnostic directly calls it when done.
   procedure Clear;

   --  The text to print for an occurrence: the whole text where it is the
   --  one that was raised, and the exception's own message otherwise -- so a
   --  handler needs no test of its own.
   --
   --  Whose text it is, is decided by comparing the occurrence's message with
   --  the message Fail put there, in full and not as a prefix. A prefix test
   --  would hand a stale diagnostic to an exception raised elsewhere whose
   --  message happened to begin the same way, and a handler printing somebody
   --  else's message is exactly the fault this package exists to prevent.
   function Text_Of
     (Occurrence : Ada.Exceptions.Exception_Occurrence) return String;

end Diagnostics;
