--  Diagnostics -- body. See the specification for why this exists.
--
--  One text at a time: a program raises a diagnostic, a handler prints it,
--  and that is the shape of every caller here. Where a program handles
--  diagnostics from more than one task, each task wants its own, and this is
--  where that would go -- a task-attributed text rather than a single one.
--  Nothing in this repository is threaded yet, so it is one, and this comment
--  is the note for whoever makes it otherwise.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 28 December 2026.

with Ada.Strings.Unbounded;

package body Diagnostics is

   use Ada.Strings.Unbounded;

   Current : Unbounded_String := Null_Unbounded_String;

   procedure Fail (Id : Ada.Exceptions.Exception_Id; Text : String) is
   begin
      Current := To_Unbounded_String (Text);
      Ada.Exceptions.Raise_Exception
        (Id,
         (if Text'Length <= Message_Limit then Text
          else Text (Text'First .. Text'First + Message_Limit - 1)));
   end Fail;

   function Full_Text return String is (To_String (Current));

   procedure Clear is
   begin
      Current := Null_Unbounded_String;
   end Clear;

   function Text_Of
     (X : Ada.Exceptions.Exception_Occurrence) return String
   is
      Message : constant String := Ada.Exceptions.Exception_Message (X);
      Whole   : constant String := To_String (Current);
   begin
      --  The kept text belongs to this occurrence when the message is its
      --  beginning: that is what Fail guarantees, and it is enough to tell
      --  our own diagnostics from a Constraint_Error raised elsewhere.
      if Whole'Length >= Message'Length
        and then Message'Length > 0
        and then Whole (Whole'First .. Whole'First + Message'Length - 1) =
                 Message
      then
         return Whole;
      end if;
      return Message;
   end Text_Of;

end Diagnostics;
