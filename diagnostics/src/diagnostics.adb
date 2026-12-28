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

   --  The whole text given to the last Fail, in full: this is what the
   --  exception message could not hold and what a handler is to print.
   Kept_Whole_Text : Unbounded_String := Null_Unbounded_String;

   --  The first Message_Limit characters of that same text, which is what
   --  Fail put into the exception it raised. It is kept so that Text_Of can
   --  tell the occurrence Fail raised from any other occurrence a handler
   --  may catch, by comparing the whole of this against that occurrence's
   --  exception message.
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
      --  The occurrence a handler caught is the one Fail raised: its message
      --  is, in full, the message Fail put there.
      if Message'Length > 0 and then Message = To_String (Kept_Message) then
         declare
            Whole_Text : constant String := To_String (Kept_Whole_Text);
         begin
            --  This handler now has the whole text, so this package stops
            --  holding it. A later call of Text_Of is about some occurrence
            --  that has yet to be matched, and must not be given the text
            --  belonging to the one just dealt with; after Clear it answers
            --  with that occurrence's own exception message, which is the
            --  right answer for an exception this package did not raise.
            Clear;
            return Whole_Text;
         end;
      end if;

      --  Some other occurrence: the run-time's own, or one raised by a
      --  caller that did not come through Fail. Its message is all there is,
      --  and it is not truncated, because nothing cut it.
      return Message;
   end Text_Of;

end Diagnostics;
