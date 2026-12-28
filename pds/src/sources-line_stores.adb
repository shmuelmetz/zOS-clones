--  Sources.Line_Stores -- body. See sources-line_stores.ads.

with Ada.Exceptions;

package body Sources.Line_Stores is

   --  Grown by doubling, from a size that holds a small member outright: a
   --  source is read once and asked about many times, so the cost that
   --  matters is the asking, not the growing.
   First_Size : constant := 64;

   procedure Make_Room (S : in out Store) is
   begin
      if S.Lines = null then
         S.Lines := new Line_Array (1 .. First_Size);
      elsif S.Used = S.Lines'Last then
         declare
            Bigger : constant Line_Array_Access :=
              new Line_Array (1 .. 2 * S.Lines'Last);
         begin
            Bigger (1 .. S.Used) := S.Lines (1 .. S.Used);
            S.Lines := Bigger;
         end;
      end if;
   end Make_Room;

   procedure Add (S : in out Store; Text : String;
                  Number : Line_Number := No_Number) is
   begin
      Make_Room (S);
      S.Used := S.Used + 1;
      S.Lines (S.Used) := (Text => new String'(Text), Number => Number);
      if Number /= No_Number then
         S.Numbered := True;
      end if;
   end Add;

   procedure Split (S : in out Store; Text : String) is
      First : Integer := Text'First;
      I     : Integer := Text'First;
   begin
      while I <= Text'Last loop
         if Text (I) = Character'Val (10) then          --  LF
            Add (S, Text (First .. I - 1));
            First := I + 1;
         elsif Text (I) = Character'Val (13) then       --  CR, or CR LF
            Add (S, Text (First .. I - 1));
            if I < Text'Last and then Text (I + 1) = Character'Val (10) then
               I := I + 1;
            end if;
            First := I + 1;
         end if;
         I := I + 1;
      end loop;

      --  What is left after the last line end is a line; a file that ends
      --  with a line end does not gain an empty one.
      if First <= Text'Last then
         Add (S, Text (First .. Text'Last));
      end if;
   end Split;

   function Count (S : Store) return Natural is (S.Used);

   procedure Check (S : Store; Index : Positive) is
   begin
      if Index > S.Used then
         Ada.Exceptions.Raise_Exception
           (No_Such_Line'Identity,
            "this source has" & Natural'Image (S.Used) &
            " lines; there is no number" & Positive'Image (Index));
      end if;
   end Check;

   function Text (S : Store; Index : Positive) return String is
   begin
      Check (S, Index);
      return S.Lines (Index).Text.all;
   end Text;

   function Number (S : Store; Index : Positive) return Line_Number is
   begin
      Check (S, Index);
      return S.Lines (Index).Number;
   end Number;

   function Any_Numbered (S : Store) return Boolean is (S.Numbered);

end Sources.Line_Stores;
