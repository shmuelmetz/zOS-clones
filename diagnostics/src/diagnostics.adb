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

   --  Where to end a message of Message_Limit characters so that it does not
   --  end in the middle of a UTF-8 sequence. Member names may hold any
   --  Unicode letter or digit (member_names.ads), so a diagnostic naming a
   --  member can carry Hebrew, Greek or Cyrillic, and the limit counts
   --  Character, which here is an octet.
   --
   --  Cutting mid-sequence would put octets that are not UTF-8 into the
   --  exception message. The damage is not to this package -- the whole text
   --  is kept whatever happens -- but to whoever reads the message: a
   --  console shows a replacement character or worse, a log pipeline that
   --  validates its input can reject the line and lose the diagnostic
   --  altogether, and a handler that decodes the message for display raises
   --  Ada.Strings.UTF_Encoding.Encoding_Error while handling an exception,
   --  which turns a diagnostic into a second fault with no text at all.
   --
   --  A continuation octet is 2#10xxxxxx#, and a leading octet says how
   --  many octets its character has: 2#110xxxxx# two, 2#1110xxxx# three,
   --  2#11110xxx# four. So the end moves back to the leading octet of the
   --  character it fell in, and then keeps that character if it ends at or
   --  before the limit and drops it if it does not. The message loses at
   --  most three octets, and the whole text keeps them.
   function End_Of_Message (Text : String) return Natural is
      Limit : constant Natural := Text'First + Message_Limit - 1;
      Leading : Natural := Limit;
   begin
      if Text'Length <= Message_Limit then
         return Text'Last;
      end if;

      --  Back to the leading octet of the character the limit fell in.
      while Leading >= Text'First
        and then Character'Pos (Text (Leading)) in 16#80# .. 16#BF#
      loop
         Leading := Leading - 1;
      end loop;

      if Leading < Text'First then
         --  Continuation octets all the way back: the text is not UTF-8 at
         --  all, and nothing here can make it so. Cut at the limit and let
         --  whoever reads it see what it is.
         return Limit;
      end if;

      declare
         Lead : constant Natural := Character'Pos (Text (Leading));
         Octets : constant Natural :=
           (if Lead < 16#80# then 1          --  ASCII
            elsif Lead < 16#C0# then 1       --  not a leading octet
            elsif Lead < 16#E0# then 2
            elsif Lead < 16#F0# then 3
            else 4);
      begin
         --  The character ends here. It is whole if it ends at or before the
         --  limit, which is so of an ASCII character at the limit and of a
         --  longer one whose last octet is the limit.
         if Leading + Octets - 1 <= Limit then
            return Leading + Octets - 1;
         else
            return Leading - 1;
         end if;
      end;
   end End_Of_Message;

   procedure Fail (Id : Ada.Exceptions.Exception_Id; Text : String) is
      Message : constant String :=
        Text (Text'First .. End_Of_Message (Text));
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
         --  Reading does not clear. It did until 30 December 2026, on the
         --  argument that a handler which has the whole text no longer needs
         --  this package to hold it, and that a later call must not be given
         --  text belonging to an occurrence already dealt with. The second
         --  half of that is true and is what the comparison above enforces;
         --  the clearing added nothing to it and cost correctness, because
         --  two reads of ONE occurrence then answered differently -- the
         --  first the whole text, the second the truncated exception
         --  message. A handler that prints the diagnostic and then looks in
         --  it for what to do next is an ordinary handler, and it was being
         --  handed a text cut at 200 characters.
         --
         --  Found by the first test that called this service rather than
         --  running a command (framework.md section 8, rule 13): it checked
         --  a refusal for two phrases, and the second was past the cut.
         --
         --  What is held is still at most one diagnostic: Fail replaces it,
         --  and Clear empties it for a caller that wants it gone.
         return To_String (Kept_Whole_Text);
      end if;

      --  Some other occurrence: the run-time's own, or one raised by a
      --  caller that did not come through Fail. Its message is all there is,
      --  and it is not truncated, because nothing cut it.
      return Message;
   end Text_Of;

end Diagnostics;
