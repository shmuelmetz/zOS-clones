--  Diagnostics -- an exception's whole text, however long.
--
--  WHAT THIS IS. A small package that every project in the repository uses
--  in place of Ada.Exceptions.Raise_Exception. A caller raises its exception
--  through Fail, giving the whole diagnostic text; a handler prints that
--  text through Text_Of. Four operations and no state a caller manages:
--  Fail, Text_Of, Whole_Text_Of_Last_Diagnostic and Clear, all declared
--  below.
--
--  WHY IT EXISTS (Shmuel, 28 December 2026, on being shown a message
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
--  So a diagnostic is raised through Fail, which keeps the diagnostic's whole
--  text in this package and puts as much of that text as will fit into the
--  exception message. A caller that knows nothing of this package still gets
--  the beginning of the text from Ada.Exceptions.Exception_Message; one that
--  calls Text_Of, or Whole_Text_Of_Last_Diagnostic, gets all of it.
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

   --  Raise the exception Id, with Text as its diagnostic. Text says what is
   --  wrong and carries the identifying details -- the file, the member, the
   --  line, the value -- as PERSONAL-RULES.md requires of a message.
   --
   --  The whole of Text is kept in this package, where
   --  Whole_Text_Of_Last_Diagnostic and Text_Of return it. The exception
   --  Id is raised with the first Message_Limit characters of Text as its
   --  exception message, since that is all an exception message holds, so a
   --  handler that reads Ada.Exceptions.Exception_Message and nothing else
   --  loses the tail of Text but not its beginning.
   procedure Fail (Id : Ada.Exceptions.Exception_Id; Text : String)
   with No_Return;

   --  The whole text given to the last Fail, which is the text the exception
   --  message holds only the first Message_Limit characters of. "" where no
   --  Fail has happened since the last Clear. A handler prints this in place
   --  of Ada.Exceptions.Exception_Message.
   function Whole_Text_Of_Last_Diagnostic return String;

   --  Forget the text this package is holding for the last Fail. What is
   --  held is at most one diagnostic in any case, since Fail replaces it;
   --  Clear is for a caller that wants it gone sooner.
   --
   --  Text_Of does NOT clear (changed 30 December 2026). It did, so that a
   --  handler which had the text left none behind it -- but then two reads
   --  of one occurrence answered differently, the first with the whole text
   --  and the second with the exception message cut at Message_Limit, and a
   --  handler that prints a diagnostic and then looks in it for what to do
   --  next is an ordinary handler. What keeps one occurrence's text from
   --  reaching another is the comparison in Text_Of, which is unchanged.
   procedure Clear;

   --  The text to print for the occurrence a handler has caught: the whole
   --  text given to Fail where Fail is what raised this occurrence, and the
   --  occurrence's own exception message where it is not -- so a handler
   --  prints Text_Of (E) and needs no test of its own, whether the exception
   --  came from this project or from the run-time.
   --
   --  Which of the two it is, is decided by comparing the occurrence's
   --  exception message with the message Fail put into the exception it
   --  raised, in full and not as a prefix. A prefix test would hand the text
   --  of the last Fail to an exception raised elsewhere whose message
   --  happened to begin the same way, and a handler printing a diagnostic
   --  belonging to some other occurrence is exactly the fault this package
   --  exists to prevent.
   function Text_Of
     (Occurrence : Ada.Exceptions.Exception_Occurrence) return String;

end Diagnostics;
