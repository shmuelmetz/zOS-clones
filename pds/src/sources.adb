--  Sources -- body. See sources.ads. Only what the class settles for every
--  kind lives here: the number form, and the code page questions.

with Diagnostics;
with Ada.Strings.Fixed;
with Ada.Characters.Handling;

package body Sources is

   function Whole (Lines : Natural) return Line_Number is
   begin
      if Lines > Largest_Whole_Lines then
         Diagnostics.Fail
           (Not_A_Number'Identity,
            "line number" & Natural'Image (Lines) & " is past" &
            Natural'Image (Largest_Whole_Lines) &
            ", the largest any numbering here writes (eight digits)");
      end if;
      return (Of_Scheme => Whole_Lines,
              Count     => Thousandths (Lines) * 1000);
   end Whole;

   function Fraction (In_Thousandths : Thousandths) return Line_Number is
     (Of_Scheme => Fractional, Count => In_Thousandths);

   function In_Thousandths (N : Line_Number) return Thousandths is
   begin
      if not Has_Number (N) then
         Diagnostics.Fail
           (No_Number_Held'Identity,
            "this line has no number of its own, so there is none to" &
            " convert: a line with no number is not line zero");
      end if;
      return N.Count;
   end In_Thousandths;

   function Image (N : Line_Number) return String is

      function Trimmed (Of_Count : Thousandths) return String is
        (Ada.Strings.Fixed.Trim
           (Thousandths'Image (Of_Count), Ada.Strings.Both));

   begin
      case N.Of_Scheme is
         when Absent =>
            --  No number is not the number zero, and never prints as one.
            return "none";

         when Whole_Lines =>
            --  ISPF's and IEBUPDTE's: digits in columns of a record, where
            --  a fraction cannot be written, so none is written here.
            return Trimmed (N.Count / 1000);

         when Fractional =>
            --  WYLBUR's: thousandths are three digits, zeroes and all --
            --  1.000, not 1.0.
            return Trimmed (N.Count / 1000) & "." &
                   Ada.Strings.Fixed.Tail
                     (Trimmed (N.Count mod 1000), 3, '0');
      end case;
   end Image;

   function Shown (S : Source'Class; Index : Positive) return String is
      N : constant Line_Number := Sequence_Number_Of (S, Index);
   begin
      if not Has_Number (N) then
         --  Dots the width of this source's numbers, so a line with none
         --  sits in the column the numbers sit in.
         return [1 .. Number_Width (S) => '.'];
      end if;
      return Image (N);
   end Shown;

   --  Order is the thousandths, which both numbered schemes keep, so a
   --  comparison is written once however the two numbers are written.
   procedure Both_Numbered (A, B : Line_Number; What : String) is
   begin
      if not Has_Number (A) or else not Has_Number (B) then
         Diagnostics.Fail
           (No_Number_Held'Identity,
            "a line with no number of its own cannot be " & What &
            " one that has: there is nothing to order it by");
      end if;
   end Both_Numbered;

   function "<" (A, B : Line_Number) return Boolean is
   begin
      Both_Numbered (A, B, "compared with");
      return A.Count < B.Count;
   end "<";

   function ">" (A, B : Line_Number) return Boolean is
   begin
      Both_Numbered (A, B, "compared with");
      return A.Count > B.Count;
   end ">";

   overriding function "=" (A, B : Line_Number) return Boolean is
   begin
      --  A whole 100 and a fractional 100.000 are the same line written two
      --  ways. A line with no number equals only another with none -- and
      --  not a line numbered zero, which is a line number and a real one.
      if not Has_Number (A) or else not Has_Number (B) then
         return Has_Number (A) = Has_Number (B);
      end if;
      return A.Count = B.Count;
   end "=";

   function Image (L : Modification_Level) return String is
   begin
      if not L.Recorded then
         return "none";
      end if;
      declare
         Digits_Of : constant String := Level_Number'Image (L.Level);
      begin
         --  Two digits, as ISPF writes them: 01, not 1.
         if L.Level < 10 then
            return "0" & Digits_Of (Digits_Of'Last);
         end if;
         return Digits_Of (Digits_Of'First + 1 .. Digits_Of'Last);
      end;
   end Image;

   function Value (S : String) return Line_Number is
      Text  : constant String :=
        Ada.Strings.Fixed.Trim (S, Ada.Strings.Both);
      Dot   : constant Natural := Ada.Strings.Fixed.Index (Text, ".");

      function Digits_Only (T : String) return Boolean is
      begin
         if T'Length = 0 then
            return False;
         end if;
         for C of T loop
            if not Ada.Characters.Handling.Is_Digit (C) then
               return False;
            end if;
         end loop;
         return True;
      end Digits_Only;

      procedure Reject is
      begin
         Diagnostics.Fail
           (Not_A_Number'Identity,
            """" & S & """ is not a line number (iiii for a whole number," &
            " iiii.fff for a fractional one)");
      end Reject;

   begin
      --  The TEXT says which scheme the number is in: a dot is WYLBUR's
      --  form, and digits alone are a whole number. Somebody who types
      --  12.345 means a fractional number, and nothing has to guess.
      if Dot = 0 then
         if not Digits_Only (Text) then
            Reject;
         end if;
         --  Whole raises Not_A_Number past eight digits, which is the
         --  largest any numbering here writes. Until 30 December 2026 this
         --  function kept a bound of its own, 99 999, left behind when the
         --  type was widened to hold an eight-digit field: it refused
         --  "100000" as "over 99999.999" while the type held it and every
         --  reader read it.
         return Whole (Natural'Value (Text));
      end if;

      declare
         Left  : constant String := Text (Text'First .. Dot - 1);
         Right : constant String := Text (Dot + 1 .. Text'Last);
         Part  : Natural := 0;
      begin
         if not Digits_Only (Left) or else Right'Length > 3 then
            Reject;
         end if;
         if Right'Length > 0 then
            if not Digits_Only (Right) then
               Reject;
            end if;
            --  "5" means .500, not .005: thousandths are padded right.
            Part := Natural'Value (Ada.Strings.Fixed.Head (Right, 3, '0'));
         end if;
         if Natural'Value (Left) > Largest_Whole_Lines then
            Diagnostics.Fail
              (Not_A_Number'Identity,
               """" & S & """ is past" &
               Natural'Image (Largest_Whole_Lines) &
               ", the largest whole line number any numbering here writes");
         end if;
         return Fraction (Thousandths'Value (Left) * 1000 +
                          Thousandths (Part));
      end;
   end Value;

   --  Derived, not stored: where the line sits in the source as it stands.
   function Physical_Line (S : Source'Class; Index : Positive)
      return Positive
   is
   begin
      if Index > S.Line_Count then
         Diagnostics.Fail
           (No_Such_Line'Identity,
            "this source has" & Natural'Image (S.Line_Count) &
            " lines; there is no number" & Positive'Image (Index));
      end if;
      return Index;
   end Physical_Line;

   function Code_Page (S : Source'Class) return String is
      A : constant Members.Member_Attributes := S.Attributes;
   begin
      return (if A.Page_Length = 0 then "" else A.Page (1 .. A.Page_Length));
   end Code_Page;

   function Code_Page_Unknown (S : Source'Class) return Boolean is
     (S.Attributes.Page_Length = 0);

end Sources;
