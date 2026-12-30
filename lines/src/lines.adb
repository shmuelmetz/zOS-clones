--  Lines -- body. See lines.ads.

with Diagnostics;
with Ada.Unchecked_Deallocation;

package body Lines is

   --  A line that goes out of the sequence is freed. Sources.Line_Stores does
   --  not free, and is right not to: a source is read once and then only
   --  asked about. A sequence is EDITED -- a session may replace the same
   --  line a thousand times -- so what it drops has to go back.
   --
   --  This is safe beside the editing history that may yet be written over
   --  this package (dcf/design.md section 1.7): a history records what it was
   --  told to do, text and all, and does not hold the sequence's own
   --  pointers. If it held them it could not survive a Clear either.
   procedure Free is
     new Ada.Unchecked_Deallocation (String, Line_Access);

   First_Size : constant := 64;

   --  What a refusal says: the position asked for and what there is, because
   --  either alone leaves the reader to guess the other.
   procedure No_Line (Position : Positive; Count : Natural; What : String) is
   begin
      Diagnostics.Fail
        (No_Such_Line'Identity,
         "there is no line" & Positive'Image (Position) & " to " & What &
         ": the sequence has" & Natural'Image (Count) &
         (if Count = 1 then " line" else " lines"));
   end No_Line;

   procedure Make_Room (S : in out Sequence) is
   begin
      if S.Held = null then
         S.Held := new Line_Array (1 .. First_Size);
      elsif S.Used = S.Held'Last then
         declare
            Bigger : constant Line_Array_Access :=
              new Line_Array (1 .. 2 * S.Held'Last);
         begin
            Bigger (1 .. S.Used) := S.Held (1 .. S.Used);
            S.Held := Bigger;
         end;
      end if;
   end Make_Room;

   function Count (S : Sequence) return Natural is (S.Used);

   function Exists (S : Sequence; Position : Positive) return Boolean is
     (Position <= S.Used);

   function Text (S : Sequence; Position : Positive) return String is
   begin
      if not Exists (S, Position) then
         No_Line (Position, S.Used, "read");
      end if;
      return S.Held (Position).all;
   end Text;

   procedure Append (S : in out Sequence; Text : String) is
   begin
      Make_Room (S);
      S.Used := S.Used + 1;
      --  The line's text is its own: what the caller holds is copied, so
      --  freeing or overwriting that buffer does not change the sequence.
      S.Held (S.Used) := new String'(Text);
   end Append;

   procedure Insert (S : in out Sequence; Before : Positive; Text : String) is
   begin
      --  Before = Count + 1 is the line Append puts there, so it is allowed;
      --  past that there is nothing to insert before.
      if Before > S.Used + 1 then
         No_Line (Before, S.Used, "insert before");
      end if;

      Make_Room (S);
      --  The lines from Before on move up one. Copied backwards so that no
      --  line is overwritten before it has been moved.
      for I in reverse Before .. S.Used loop
         S.Held (I + 1) := S.Held (I);
      end loop;
      S.Held (Before) := new String'(Text);
      S.Used := S.Used + 1;
   end Insert;

   procedure Replace (S : in out Sequence; Position : Positive; Text : String)
   is
   begin
      if not Exists (S, Position) then
         No_Line (Position, S.Used, "replace");
      end if;
      Free (S.Held (Position));
      S.Held (Position) := new String'(Text);
   end Replace;

   procedure Delete (S : in out Sequence; From, To : Positive) is
   begin
      --  The empty range deletes nothing and is not an error, as in a loop.
      if From > To then
         return;
      end if;

      --  Refused whole, before anything moves: a range with one end past the
      --  sequence deletes nothing at all (rule 0e).
      if not Exists (S, From) then
         No_Line (From, S.Used, "delete from");
      end if;
      if not Exists (S, To) then
         No_Line (To, S.Used, "delete to");
      end if;

      declare
         Gone : constant Natural := To - From + 1;
      begin
         for I in From .. To loop
            Free (S.Held (I));
         end loop;
         for I in To + 1 .. S.Used loop
            S.Held (I - Gone) := S.Held (I);
         end loop;
         S.Used := S.Used - Gone;
      end;
   end Delete;

   procedure Delete (S : in out Sequence; Position : Positive) is
   begin
      if not Exists (S, Position) then
         No_Line (Position, S.Used, "delete");
      end if;
      Delete (S, Position, Position);
   end Delete;

   procedure Clear (S : in out Sequence) is
   begin
      for I in 1 .. S.Used loop
         Free (S.Held (I));
      end loop;
      S.Used := 0;
   end Clear;

end Lines;
