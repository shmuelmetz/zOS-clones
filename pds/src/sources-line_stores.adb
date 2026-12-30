--  Sources.Line_Stores -- body. See sources-line_stores.ads.

with Diagnostics;
with Ada.Characters.Handling;

package body Sources.Line_Stores is

   --  A string in quotation marks, for a message that shows what it read.
   function Quoted (S : String) return String is
     (Character'Val (34) & S & Character'Val (34));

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
                  Number : Line_Number := No_Number;
                  Level  : Modification_Level := No_Level) is
   begin
      Make_Room (S);
      S.Used := S.Used + 1;
      S.Lines (S.Used) := (Text   => new String'(Text),
                           Number => Number,
                           Level  => Level);
      if Number /= No_Number then
         S.Numbered := True;
      end if;
   end Add;

   procedure Split (S : in out Store; Text : String) is
      First : Integer := Text'First;
      I     : Integer := Text'First;
   begin
      --  Start from empty. Without this, a source parsed twice held every
      --  line twice -- Open parses, and a caller that then called Parse got
      --  six lines from a file of three, with no complaint from anything.
      --  Found on 30 December 2026 by the first test that called the package
      --  instead of running pdsutil (framework.md section 8, rule 13).
      S.Used     := 0;
      S.Numbered := False;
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

   procedure Split_Numbered
     (S          : in out Store;
      Text       : String;
      First      : Positive;
      Last       : Positive;
      From       : String;
      Level_Last : Natural := 0)
   is
      Records : Store;

      --  The whole field: the number, and the level's two columns where
      --  there are any. Both come out of the text, since both are the
      --  field's and neither is what the line says.
      Field_Last : constant Positive :=
        (if Level_Last > Last then Level_Last else Last);
   begin
      --  Start from empty, as Split does and for the same reason: this fills
      --  S through the loop below rather than through Split, so clearing the
      --  local store is not clearing S.
      S.Used     := 0;
      S.Numbered := False;

      Split (Records, Text);

      for I in 1 .. Count (Records) loop
         declare
            Record_Text : constant String := Line_Stores.Text (Records, I);
            --  A record too short for the field carries no number: the last
            --  record of a file is often short, and that is not an error.
            Has   : constant Boolean := Record_Text'Length >= Field_Last;
            Digits_Field : constant String :=
              (if Has
               then Record_Text (Record_Text'First + First - 1 .. Record_Text'First + Last - 1)
               else "");
            --  The level's own columns, read as ISPF wrote them. A field
            --  of blanks there is a line with no level recorded, not level
            --  zero: 00 is a level.
            Level_Field : constant String :=
              (if Has and then Level_Last > Last
               then Record_Text (Record_Text'First + Last .. Record_Text'First + Level_Last - 1)
               else "");
            Blank : Boolean := True;
            Num   : Line_Number := No_Number;
            Lvl   : Modification_Level := No_Level;
         begin
            if not Has then
               Add (S, Record_Text, No_Number);
            else
               for C of Digits_Field loop
                  if C /= ' ' then
                     Blank := False;
                     if not Ada.Characters.Handling.Is_Digit (C) then
                        Diagnostics.Fail
                          (Malformed'Identity,
                           "line" & Positive'Image (I) & " of " & From &
                           " has " & Quoted (Digits_Field) & " in columns" &
                           Positive'Image (First) & " to" &
                           Positive'Image (Last) &
                           ", which is not a sequence number");
                     end if;
                  end if;
               end loop;

               --  The level beside it, where the field has one.
               if Level_Field /= "" then
                  declare
                     Trimmed : String (1 .. Level_Field'Length);
                     Len     : Natural := 0;
                  begin
                     for C of Level_Field loop
                        if C /= ' ' then
                           if not Ada.Characters.Handling.Is_Digit (C) then
                              Diagnostics.Fail
                                (Malformed'Identity,
                                 "line" & Positive'Image (I) & " of " & From &
                                 " has " & Quoted (Level_Field) &
                                 " in columns" & Positive'Image (Last + 1) &
                                 " to" & Positive'Image (Level_Last) &
                                 ", which is not a modification level");
                           end if;
                           Len := Len + 1;
                           Trimmed (Len) := C;
                        end if;
                     end loop;
                     if Len /= 0 then
                        --  A level read out of the columns IS a level, 00
                        --  included, which is why it is made rather than
                        --  assigned: the type keeps "none recorded" apart.
                        Lvl := Sources.Level_Of
                                 (Level_Number'Value (Trimmed (1 .. Len)));
                     end if;
                  end;
               end if;

               if not Blank then
                  --  A sequence number is whole, so it is thousandths with
                  --  no fraction: 12 is 12_000, beside WYLBUR's 12.345.
                  declare
                     Trimmed : String (1 .. Digits_Field'Length);
                     Len     : Natural := 0;
                  begin
                     for C of Digits_Field loop
                        if C /= ' ' then
                           Len := Len + 1;
                           Trimmed (Len) := C;
                        end if;
                     end loop;
                     --  A number in columns is a WHOLE number: the
                     --  constructor says so, and nothing downstream has to
                     --  be told which scheme it is in.
                     Num := Sources.Whole (Natural'Value (Trimmed (1 .. Len)));
                  end;
               end if;

               --  The text is the record without its number, whichever end
               --  the field is at -- the standard field is the last eight
               --  columns of a fixed-length record and the first eight of a
               --  variable-length one (numbering.ads).
               --  The level's columns go with it: they are the field's and
               --  not the line's text. Until 30 December 2026 the field was
               --  the number alone, so on a variable-length record -- where
               --  the field is at the front -- the two level columns stayed
               --  in the text and were read as data.
               if First = 1 then
                  Add (S, Record_Text (Record_Text'First + Field_Last .. Record_Text'Last),
                       Num, Lvl);
               else
                  Add (S, Record_Text (Record_Text'First .. Record_Text'First + First - 2),
                       Num, Lvl);
               end if;
            end if;
         end;
      end loop;
   end Split_Numbered;

   function Count (S : Store) return Natural is (S.Used);

   procedure Check (S : Store; Index : Positive) is
   begin
      if Index > S.Used then
         Diagnostics.Fail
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

   function Level (S : Store; Index : Positive) return Modification_Level is
   begin
      Check (S, Index);
      return S.Lines (Index).Level;
   end Level;

   function Any_Numbered (S : Store) return Boolean is (S.Numbered);

end Sources.Line_Stores;
