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

   --  What went into the exception message, kept so that Text_Of can tell
   --  this occurrence from any other by comparing the whole of it.
   Raised_As : Unbounded_String := Null_Unbounded_String;

   procedure Fail (Id : Ada.Exceptions.Exception_Id; Text : String) is
      Message : constant String :=
        (if Text'Length <= Message_Limit then Text
         else Text (Text'First .. Text'First + Message_Limit - 1));
   begin
      Current   := To_Unbounded_String (Text);
      Raised_As := To_Unbounded_String (Message);
      Ada.Exceptions.Raise_Exception (Id, Message);
   end Fail;

   function Full_Text return String is (To_String (Current));

   procedure Clear is
   begin
      Current   := Null_Unbounded_String;
      Raised_As := Null_Unbounded_String;
   end Clear;

   function Text_Of
     (Occurrence : Ada.Exceptions.Exception_Occurrence) return String
   is
      Message : constant String :=
        Ada.Exceptions.Exception_Message (Occurrence);
   begin
      if Message'Length > 0 and then Message = To_String (Raised_As) then
         declare
            Whole : constant String := To_String (Current);
         begin
            --  Given away: a later handler that asks again is asking about
            --  some other occurrence, and must not be told this one's text.
            Clear;
            return Whole;
         end;
      end if;
      return Message;
   end Text_Of;

end Diagnostics;
