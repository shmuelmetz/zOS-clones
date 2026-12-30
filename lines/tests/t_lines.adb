--  t_lines.adb -- the shared line sequence: insert, delete, replace, append,
--  what a position means and what happens to one that does not exist. It
--  calls the package (framework.md section 8, rule 13); there is no command
--  to drive, because a line sequence is not something a user runs.
--
--  The suite's subject is the sequence's half of Lines, which is settled
--  whichever way dcf/design.md section 1.7's open question goes: an editing
--  history over it is the editors' decision and is not here.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Command_Line;  use Ada.Command_Line;
with Checks;            use Checks;
with Diagnostics;
with Lines;

procedure T_Lines is

   --  The lines of a sequence, joined, so that one assertion can say what the
   --  whole sequence now is rather than four saying it a line at a time.
   function Joined (S : Lines.Sequence'Class; Between : String := "|")
      return String
   is
      --  Two passes: the size first, so the result is one string and not a
      --  chain of concatenations.
      Size : Natural := 0;
   begin
      for I in 1 .. Lines.Count (Lines.Sequence (S)) loop
         Size := Size + Lines.Text (Lines.Sequence (S), I)'Length;
         if I > 1 then
            Size := Size + Between'Length;
         end if;
      end loop;

      declare
         Result : String (1 .. Size);
         At_Now : Natural := 0;

         procedure Put (Text : String) is
         begin
            Result (At_Now + 1 .. At_Now + Text'Length) := Text;
            At_Now := At_Now + Text'Length;
         end Put;

      begin
         for I in 1 .. Lines.Count (Lines.Sequence (S)) loop
            if I > 1 then
               Put (Between);
            end if;
            Put (Lines.Text (Lines.Sequence (S), I));
         end loop;
         return Result;
      end;
   end Joined;

   --  A refusal raised in a declaration escapes the block's own handler, so
   --  each is reached through a call, as the pds suites do.
   procedure Try_Text (S : in out Lines.Sequence; Position : Positive) is
      T : constant String := Lines.Text (S, Position);
      pragma Unreferenced (T);
   begin
      raise Program_Error with "a line that is not there answered its text";
   end Try_Text;

   procedure Try_Insert (S : in out Lines.Sequence; Before : Positive) is
   begin
      Lines.Insert (S, Before, "NOWHERE");
      raise Program_Error with "a line was inserted past the end";
   end Try_Insert;

   procedure Try_Replace (S : in out Lines.Sequence; Position : Positive) is
   begin
      Lines.Replace (S, Position, "NOWHERE");
      raise Program_Error with "a line that is not there was replaced";
   end Try_Replace;

   procedure Try_Delete (S : in out Lines.Sequence; Position : Positive) is
   begin
      Lines.Delete (S, Position);
      raise Program_Error with "a line that is not there was deleted";
   end Try_Delete;

   procedure Try_Delete_Range (S : in out Lines.Sequence; From, To : Positive)
   is
   begin
      Lines.Delete (S, From, To);
      raise Program_Error with "a range past the end was deleted";
   end Try_Delete_Range;

   procedure Fill (S : in out Lines.Sequence) is
   begin
      Lines.Clear (S);
      Lines.Append (S, "ONE");
      Lines.Append (S, "TWO");
      Lines.Append (S, "THREE");
      Lines.Append (S, "FOUR");
   end Fill;

   S : Lines.Sequence;

begin
   ------------------------------------------------------------------
   --  An empty sequence is a sequence: a workspace starts empty, and
   --  appending is the ordinary first operation.
   ------------------------------------------------------------------
   Check ("a new sequence has no lines", Lines.Count (S), 0);
   Check ("and no position exists in it", Lines.Exists (S, 1), False);

   Lines.Append (S, "ONE");
   Check ("appending to an empty sequence makes its first line",
          Lines.Count (S), 1);
   Check ("which is the text it was given", Lines.Text (S, 1), "ONE");
   Check ("and position 1 exists now", Lines.Exists (S, 1), True);

   Lines.Append (S, "TWO");
   Lines.Append (S, "THREE");
   Check ("append puts each line after the last", Joined (S),
          "ONE|TWO|THREE");

   ------------------------------------------------------------------
   --  Insert before, and what that does to the positions after it.
   ------------------------------------------------------------------
   Fill (S);
   Lines.Insert (S, Before => 3, Text => "NEW");
   Check ("insert puts the line where Before was", Joined (S),
          "ONE|TWO|NEW|THREE|FOUR");
   Check ("so the sequence is one longer", Lines.Count (S), 5);
   Check ("and the line that was there is now the one after",
          Lines.Text (S, 4), "THREE");

   --  A POSITION MOVES. A caller holding 3 across an insert names a
   --  different line, which is what a physical position is (lines.ads): an
   --  identity that survives an insert is a key, and a key is a numbering.
   Check ("a position held across an insert names another line",
          Lines.Text (S, 3), "NEW");

   Fill (S);
   Lines.Insert (S, Before => 1, Text => "FIRST");
   Check ("inserting before 1 puts a line at the front", Joined (S),
          "FIRST|ONE|TWO|THREE|FOUR");

   Fill (S);
   Lines.Insert (S, Before => Lines.Count (S) + 1, Text => "LAST");
   Check ("inserting before Count + 1 is the line Append puts there",
          Joined (S), "ONE|TWO|THREE|FOUR|LAST");

   ------------------------------------------------------------------
   --  Replace changes the text and nothing else.
   ------------------------------------------------------------------
   Fill (S);
   Lines.Replace (S, 2, "CHANGED");
   Check ("replace gives a line new text", Joined (S),
          "ONE|CHANGED|THREE|FOUR");
   Check ("and does not change the count", Lines.Count (S), 4);

   Fill (S);
   Lines.Replace (S, 4, "");
   Check ("a line may be replaced by nothing at all", Lines.Text (S, 4), "");
   Check ("which is a line, not the absence of one", Lines.Count (S), 4);

   ------------------------------------------------------------------
   --  Delete: one line, a range, and the empty range.
   ------------------------------------------------------------------
   Fill (S);
   Lines.Delete (S, 2);
   Check ("delete takes a line out and the rest close up", Joined (S),
          "ONE|THREE|FOUR");
   Check ("so the count is one less", Lines.Count (S), 3);

   Fill (S);
   Lines.Delete (S, 2, 3);
   Check ("a range goes out whole", Joined (S), "ONE|FOUR");

   Fill (S);
   Lines.Delete (S, 1, Lines.Count (S));
   Check ("the whole sequence can go", Lines.Count (S), 0);
   Check ("leaving a sequence, not a refusal", Lines.Exists (S, 1), False);

   Fill (S);
   Lines.Delete (S, 3, 2);
   Check ("the empty range deletes nothing and is not an error",
          Joined (S), "ONE|TWO|THREE|FOUR");

   Fill (S);
   Lines.Clear (S);
   Check ("clear empties the sequence", Lines.Count (S), 0);
   Lines.Append (S, "AGAIN");
   Check ("and it takes lines again afterwards", Joined (S), "AGAIN");

   ------------------------------------------------------------------
   --  A position that does not exist is refused, naming it and the
   --  count. Not clamped, not ignored: a caller asking for line 10 of
   --  four has a bug, and editing line 4 instead would hide it.
   ------------------------------------------------------------------
   Fill (S);
   begin
      Try_Text (S, 10);
      Failed_To_Raise ("reading a line that is not there is refused");
   exception
      when E : Lines.No_Such_Line =>
         Check_Said ("reading a line that is not there is refused",
                     Diagnostics.Text_Of (E), "no line 10");
         Check_Said ("and the refusal says what there is",
                     Diagnostics.Text_Of (E), "has 4 lines");
   end;

   begin
      Try_Replace (S, 5);
      Failed_To_Raise ("replacing a line that is not there is refused");
   exception
      when E : Lines.No_Such_Line =>
         Check_Said ("replacing a line that is not there is refused",
                     Diagnostics.Text_Of (E), "replace");
   end;

   begin
      Try_Delete (S, 5);
      Failed_To_Raise ("deleting a line that is not there is refused");
   exception
      when E : Lines.No_Such_Line =>
         Check_Said ("deleting a line that is not there is refused",
                     Diagnostics.Text_Of (E), "delete");
   end;

   --  Count + 1 is Append's line; past that there is nothing to insert
   --  before.
   begin
      Try_Insert (S, Lines.Count (S) + 2);
      Failed_To_Raise ("inserting past Count + 1 is refused");
   exception
      when E : Lines.No_Such_Line =>
         Check_Said ("inserting past Count + 1 is refused",
                     Diagnostics.Text_Of (E), "insert before");
   end;

   Check ("and the sequence is as it was, the refusal having changed"
          & " nothing", Joined (S), "ONE|TWO|THREE|FOUR");

   ------------------------------------------------------------------
   --  A range with one end past the sequence deletes NOTHING: refused
   --  whole, before anything moves (framework.md section 8, rule 0e).
   ------------------------------------------------------------------
   begin
      Try_Delete_Range (S, 3, 10);
      Failed_To_Raise ("a range past the end is refused");
   exception
      when E : Lines.No_Such_Line =>
         Check_Said ("a range past the end is refused",
                     Diagnostics.Text_Of (E), "no line 10");
   end;
   Check ("and it deletes nothing at all, not the part that existed",
          Joined (S), "ONE|TWO|THREE|FOUR");

   begin
      Try_Delete_Range (S, 7, 9);
      Failed_To_Raise ("a range starting past the end is refused");
   exception
      when E : Lines.No_Such_Line =>
         Check_Said ("a range starting past the end is refused",
                     Diagnostics.Text_Of (E), "delete from");
   end;
   Check ("leaving the sequence alone as well", Lines.Count (S), 4);

   ------------------------------------------------------------------
   --  A line's text is the sequence's own copy.
   ------------------------------------------------------------------
   Lines.Clear (S);
   declare
      Buffer : String := "MINE";
   begin
      Lines.Append (S, Buffer);
      Buffer := "GONE";
      Check ("the sequence copies what it is given", Lines.Text (S, 1),
             "MINE");
      Check ("and the caller's own buffer is its own", Buffer, "GONE");
   end;

   ------------------------------------------------------------------
   --  Enough lines to grow the store more than once, since the growth
   --  is doubling from 64 and a workspace holds a whole member.
   ------------------------------------------------------------------
   Lines.Clear (S);
   for I in 1 .. 300 loop
      Lines.Append (S, "LINE" & Integer'Image (I));
   end loop;
   Check ("a sequence grows past its first size", Lines.Count (S), 300);
   Check ("keeping the first line", Lines.Text (S, 1), "LINE 1");
   Check ("and the last", Lines.Text (S, 300), "LINE 300");
   Check ("and one in the middle", Lines.Text (S, 150), "LINE 150");

   Lines.Insert (S, Before => 1, Text => "FRONT");
   Check ("and it still inserts after growing", Lines.Text (S, 1), "FRONT");
   Check ("moving every line up one", Lines.Text (S, 301), "LINE 300");
   Check ("with the count to match", Lines.Count (S), 301);

   ------------------------------------------------------------------
   --  A line that goes out is freed (lines.adb), which an editing
   --  session makes worth doing: the same line may be replaced a
   --  thousand times. Nothing can observe a free directly, so what is
   --  asserted is that the sequence still reads correctly after many
   --  of them -- a line read after being freed would show here.
   ------------------------------------------------------------------
   Lines.Clear (S);
   Lines.Append (S, "BEFORE");
   Lines.Append (S, "KEPT");
   for I in 1 .. 500 loop
      Lines.Replace (S, 1, "ROUND" & Integer'Image (I));
   end loop;
   Check ("a line replaced five hundred times reads as the last one",
          Lines.Text (S, 1), "ROUND 500");
   Check ("and the line beside it is untouched", Lines.Text (S, 2), "KEPT");
   Check ("with the count unchanged throughout", Lines.Count (S), 2);

   for I in 1 .. 200 loop
      Lines.Append (S, "GOES");
      Lines.Delete (S, Lines.Count (S));
   end loop;
   Check ("appending and deleting two hundred times leaves what was there",
          Joined (S), "ROUND 500|KEPT");

   Set_Exit_Status (if Any_Failed then 1 else 0);
end T_Lines;
