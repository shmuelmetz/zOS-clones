--  record_io.adb -- body. See record_io.ads for the design and its reasons.

with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;

package body Record_IO is

   use type Code_Pages.Code_Point;
   use type Code_Pages.Octet;

   --  "1 record" and "2 records": a message that cannot count is a message
   --  that was not read before it was written.
   function Counted (N : Natural; Noun : String) return String is
     (Ada.Strings.Fixed.Trim (Natural'Image (N), Ada.Strings.Both) & " " &
      Noun & (if N = 1 then "" else "s"));

   --  An octet as X'nn', the way a mainframe programmer reads one.
   function Hex (B : Octet) return String is
      Digits_16 : constant String := "0123456789ABCDEF";
      Value     : constant Natural := Natural (B);
   begin
      return "X'" & Digits_16 (Digits_16'First + Value / 16) &
             Digits_16 (Digits_16'First + Value mod 16) & "'";
   end Hex;

   ------------------------------------------------------------------
   --  Reading
   ------------------------------------------------------------------

   --  The record descriptor word of a variable record: two octets of length,
   --  counting itself, then two that are zero in a record (they carry the
   --  segment flags of a spanned record, which is why a non-zero value here
   --  is refused rather than ignored).
   Descriptor_Octets : constant := 4;

   function Descriptor_Length (Data : Octets; At_Octet : Positive)
      return Natural
   is (Natural (Data (At_Octet)) * 256 + Natural (Data (At_Octet + 1)));

   --  How many records there are, so the reader can be sized before it is
   --  filled: the same walk as Fill_Spans, and the two must agree.
   function Count_Records (Data : Octets; F : Format; Length : Natural)
      return Natural
   is
      Found : Natural := 0;
      At_Octet : Positive := Data'First;
   begin
      case F is
         when Undefined =>
            return (if Data'Length = 0 then 0 else 1);

         when Fixed =>
            if Length = 0 then
               Ada.Exceptions.Raise_Exception
                 (No_Length'Identity,
                  "a fixed-length member's records are as long as its record" &
                  " length, and no record length is recorded for this one");
            end if;
            if Data'Length mod Length /= 0 then
               Ada.Exceptions.Raise_Exception
                 (Short_Record'Identity,
                  "a fixed-length member of" & Natural'Image (Length) &
                  "-octet records cannot hold " &
                  Counted (Data'Length, "octet") & ": " &
                  Counted (Data'Length / Length, "whole record") & " and " &
                  Counted (Data'Length mod Length, "octet") & " over");
            end if;
            return Data'Length / Length;

         when Variable =>
            if Length = 0 then
               Ada.Exceptions.Raise_Exception
                 (No_Length'Identity,
                  "a variable-length member's record length is the longest" &
                  " record allowed, and none is recorded for this one");
            end if;
            while At_Octet <= Data'Last loop
               if At_Octet + Descriptor_Octets - 1 > Data'Last then
                  Ada.Exceptions.Raise_Exception
                    (Short_Record'Identity,
                     "the record at octet" & Natural'Image (At_Octet) &
                     " has" &
                     Natural'Image (Data'Last - At_Octet + 1) &
                     " octets, too few for a four-octet record descriptor" &
                     " word, after" & Natural'Image (Found) &
                     " whole records");
               end if;
               declare
                  Stated : constant Natural :=
                    Descriptor_Length (Data, At_Octet);
               begin
                  if Data (At_Octet + 2) /= 0
                    or else Data (At_Octet + 3) /= 0
                  then
                     Ada.Exceptions.Raise_Exception
                       (Not_Supported'Identity,
                        "the record at octet" & Natural'Image (At_Octet) &
                        " has segment flags " &
                        Hex (Data (At_Octet + 2)) & " " &
                        Hex (Data (At_Octet + 3)) &
                        ", so it is a spanned record; spanned records are" &
                        " not read yet, and reading one as unspanned would" &
                        " truncate it");
                  end if;
                  if Stated < Descriptor_Octets then
                     Ada.Exceptions.Raise_Exception
                       (Malformed'Identity,
                        "the record descriptor word at octet" &
                        Natural'Image (At_Octet) & " says" &
                        Natural'Image (Stated) &
                        " octets, and a record cannot be shorter than its" &
                        " own four-octet descriptor");
                  end if;
                  if Stated > Length then
                     Ada.Exceptions.Raise_Exception
                       (Too_Long'Identity,
                        "the record at octet" & Natural'Image (At_Octet) &
                        " is" & Natural'Image (Stated) &
                        " octets where the member's record length allows" &
                        Natural'Image (Length));
                  end if;
                  if At_Octet + Stated - 1 > Data'Last then
                     Ada.Exceptions.Raise_Exception
                       (Short_Record'Identity,
                        "the record at octet" & Natural'Image (At_Octet) &
                        " says it is" & Natural'Image (Stated) &
                        " octets, and the member ends after" &
                        Natural'Image (Data'Last - At_Octet + 1));
                  end if;
                  Found := Found + 1;
                  At_Octet := At_Octet + Stated;
               end;
            end loop;
            return Found;
      end case;
   end Count_Records;

   function Open (Data : Octets; F : Format; Length : Natural) return Reader is
      Total : constant Natural := Count_Records (Data, F, Length);
   begin
      return R : Reader (Data_Length => Data'Length, Records => Total) do
         R.Layout := F;
         R.Size := Length;
         if Data'Length > 0 then
            R.Data := Data;
         end if;

         case F is
            when Undefined =>
               if Total = 1 then
                  R.Spans (1) := (First => 1, Length => Data'Length);
               end if;

            when Fixed =>
               for I in 1 .. Total loop
                  R.Spans (I) := (First  => (I - 1) * Length + 1,
                                  Length => Length);
               end loop;

            when Variable =>
               declare
                  At_Octet : Positive := 1;
               begin
                  for I in 1 .. Total loop
                     declare
                        Stated : constant Natural :=
                          Descriptor_Length (R.Data, At_Octet);
                     begin
                        --  The descriptor describes the record; it is not
                        --  part of it.
                        R.Spans (I) :=
                          (First  => At_Octet + Descriptor_Octets,
                           Length => Stated - Descriptor_Octets);
                        At_Octet := At_Octet + Stated;
                     end;
                  end loop;
               end;
         end case;
      end return;
   end Open;

   function Count (R : Reader) return Natural is (R.Records);
   function Format_Of (R : Reader) return Format is (R.Layout);
   function Length_Of (R : Reader) return Natural is (R.Size);

   procedure Check_Index (R : Reader; Index : Positive) is
   begin
      if Index > R.Records then
         Ada.Exceptions.Raise_Exception
           (No_Such_Record'Identity,
            "this member holds" & Natural'Image (R.Records) &
            " records; there is no record" & Positive'Image (Index));
      end if;
   end Check_Index;

   function Record_Octets (R : Reader; Index : Positive) return Octets is
   begin
      Check_Index (R, Index);
      declare
         S : constant Span := R.Spans (Index);
      begin
         if S.Length = 0 then
            return Octets'(1 .. 0 => 0);
         end if;
         return R.Data (S.First .. S.First + S.Length - 1);
      end;
   end Record_Octets;

   function Record_Length (R : Reader; Index : Positive) return Natural is
   begin
      Check_Index (R, Index);
      return R.Spans (Index).Length;
   end Record_Length;

   ------------------------------------------------------------------
   --  Writing
   ------------------------------------------------------------------

   function Space_In (P : Code_Pages.Page_Access) return Octet is
     (Code_Pages.To_Octet (P.all, Code_Pages.Code_Point (Character'Pos (' '))));

   function Build
     (Items  : Octets;
      Sizes  : Lengths;
      F      : Format;
      Length : Natural;
      Pad    : Octet) return Octets
   is
      --  How long the member will be, worked out before anything is laid
      --  out, so that a refusal happens before a half-built member exists.
      function Total_Octets return Natural is
         Total : Natural := 0;
         Given : Natural := 0;
      begin
         for Size of Sizes loop
            Given := Given + Size;
         end loop;
         if Given /= Items'Length then
            Ada.Exceptions.Raise_Exception
              (Inconsistent'Identity,
               "the" & Natural'Image (Sizes'Length) & " records given add up" &
               " to" & Natural'Image (Given) & " octets, and" &
               Natural'Image (Items'Length) & " were handed over");
         end if;
         for I in Sizes'Range loop
            declare
               This : constant Natural := Sizes (I);
            begin
               case F is
                  when Fixed =>
                     if This > Length then
                        Ada.Exceptions.Raise_Exception
                          (Too_Long'Identity,
                           "record" & Positive'Image (I - Sizes'First + 1) &
                           " is" & Natural'Image (This) &
                           " octets where the record length is" &
                           Natural'Image (Length) &
                           "; it is not truncated to fit");
                     end if;
                     Total := Total + Length;
                  when Variable =>
                     if This + Descriptor_Octets > Length then
                        Ada.Exceptions.Raise_Exception
                          (Too_Long'Identity,
                           "record" & Positive'Image (I - Sizes'First + 1) &
                           " is" & Natural'Image (This) &
                           " octets, which with its four-octet descriptor" &
                           " exceeds the record length of" &
                           Natural'Image (Length));
                     end if;
                     Total := Total + This + Descriptor_Octets;
                  when Undefined =>
                     Total := Total + This;
               end case;
            end;
         end loop;
         return Total;
      end Total_Octets;

   begin
      if Length = 0 and then F /= Undefined then
         Ada.Exceptions.Raise_Exception
           (No_Length'Identity,
            "writing " &
            (if F = Fixed then "fixed" else "variable") &
            "-length records needs a record length, and none was given");
      end if;

      declare
         Result   : Octets (1 .. Total_Octets);
         At_Octet : Positive := 1;
         From     : Positive := Items'First;
      begin
         for I in Sizes'Range loop
            declare
               This : constant Octets :=
                 (if Sizes (I) = 0 then Octets'(1 .. 0 => 0)
                  else Items (From .. From + Sizes (I) - 1));
            begin
               From := From + Sizes (I);
               case F is
                  when Fixed =>
                     --  The record, then padding to the record length: the
                     --  pad came from the caller's code page, not from here.
                     for K in 1 .. Length loop
                        Result (At_Octet + K - 1) :=
                          (if K <= This'Length
                           then This (This'First + K - 1) else Pad);
                     end loop;
                     At_Octet := At_Octet + Length;

                  when Variable =>
                     declare
                        Stated : constant Natural :=
                          This'Length + Descriptor_Octets;
                     begin
                        Result (At_Octet) := Octet (Stated / 256);
                        Result (At_Octet + 1) := Octet (Stated mod 256);
                        Result (At_Octet + 2) := 0;
                        Result (At_Octet + 3) := 0;
                        for K in 1 .. This'Length loop
                           Result (At_Octet + Descriptor_Octets + K - 1) :=
                             This (This'First + K - 1);
                        end loop;
                        At_Octet := At_Octet + Stated;
                     end;

                  when Undefined =>
                     for K in 1 .. This'Length loop
                        Result (At_Octet + K - 1) := This (This'First + K - 1);
                     end loop;
                     At_Octet := At_Octet + This'Length;
               end case;
            end;
         end loop;
         return Result;
      end;
   end Build;

   ------------------------------------------------------------------
   --  Text, through the code page service
   ------------------------------------------------------------------

   function First_Undefined
     (P : Code_Pages.Page_Access; Data : Octets) return Natural is
   begin
      for I in Data'Range loop
         if Code_Pages.Is_Undefined (P.all, Data (I)) then
            return I - Data'First + 1;
         end if;
      end loop;
      return 0;
   end First_Undefined;

   function Text (P : Code_Pages.Page_Access; Data : Octets) return String is
      Wide : Wide_Wide_String (1 .. Data'Length);
      Last : Natural := 0;
   begin
      for I in Data'Range loop
         declare
            Point : constant Code_Pages.Code_Point :=
              Code_Pages.To_Code_Point (P.all, Data (I));
         begin
            if Point = Code_Pages.No_Code_Point then
               Ada.Exceptions.Raise_Exception
                 (Undefined_Octet'Identity,
                  "octet" & Natural'Image (I - Data'First + 1) &
                  " of this record is " & Hex (Data (I)) &
                  ", which code page " & Code_Pages.Name (P.all) &
                  " leaves undefined; nothing is substituted for it");
            end if;
            Last := Last + 1;
            Wide (Last) := Wide_Wide_Character'Val (Point);
         end;
      end loop;
      return Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode
        (Wide (1 .. Last));
   end Text;

   function Octets_Of
     (P : Code_Pages.Page_Access; Text : String) return Octets
   is
      Wide : constant Wide_Wide_String :=
        Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Decode (Text);
      Result : Octets (1 .. Wide'Length);
      At_Octet : Natural := 0;
   begin
      for C of Wide loop
         At_Octet := At_Octet + 1;
         --  To_Octet raises Not_Represented, naming the code point and the
         --  page: a character the page cannot hold is an error, never a
         --  question mark.
         Result (At_Octet) := Code_Pages.To_Octet
           (P.all, Code_Pages.Code_Point (Wide_Wide_Character'Pos (C)));
      end loop;
      return Result (1 .. At_Octet);
   end Octets_Of;

end Record_IO;
