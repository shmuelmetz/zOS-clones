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

   Kept_Whole_Text : Unbounded_String := Null_Unbounded_String;

   --  What went into the exception message, kept so that Text_Of can tell
   --  this occurrence from any other by comparing the whole of it.
   Kept_Message : Unbounded_String := Null_Unbounded_String;

   procedure Fail (Id : Ada.Exceptions.Exception_Id; Text : String) is
      Message : constant String :=
        (if Text'Length <= Message_Limit then Text
         else Text (Text'First .. Text'First + Message_Limit - 1));
   begin
      Kept_Whole_Text := To_Unbounded_String (Text);
      Kept_Message    := To_Unbounded_String (Message);
      Ada.Exceptions.Raise_Exception (Id, Message);
   end Fail;

   function Whole_Text_Of_Last_Diagnostic return String is
     (To_String (Kept_Whole_Text));

   procedure Clear is
   begin
      Kept_Whole_Text := Null_Unbounded_String;
      Kept_Message    := Null_Unbounded_String;
   end Clear;

   function Text_Of
     (Occurrence : Ada.Exceptions.Exception_Occurrence) return String
   is
      Message : constant String :=
        Ada.Exceptions.Exception_Message (Occurrence);
   begin
      if Message'Length > 0 and then Message = To_String (Kept_Message) then
         declare
            Whole_Text : constant String := To_String (Kept_Whole_Text);
         begin
            --  Given away: a later handler that asks again is asking about
            --  some other occurrence, and must not be told this one's text.
            Clear;
            return Whole_Text;
         end;
      end if;
      return Message;
   end Text_Of;

end Diagnostics;
