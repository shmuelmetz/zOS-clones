--  Sources -- body. See sources.ads. Only what the class settles for every
--  kind lives here: the number form, and the code page questions.

with Diagnostics;
with Ada.Strings.Fixed;
with Ada.Characters.Handling;

package body Sources is

   function Image (N : Line_Number) return String is
      Whole : constant Line_Number := N / 1000;
      Part  : constant Line_Number := N mod 1000;
      Frac  : String (1 .. 3);
   begin
      --  No number is not the number zero. Rendering No_Number as "0.000"
      --  claims a line number the line has not got, which is what
      --  sources.ads forbids a caller to do; pdsutil had to guard against
      --  this itself, printing dots instead, and a second caller would have
      --  had to repeat the guard. The facility answers for it now (30
      --  December 2026).
      if N = No_Number then
         return "none";
      end if;

      --  Thousandths are three digits, zeroes and all: 1.000, not 1.0.
      Frac := Ada.Strings.Fixed.Tail
                (Ada.Strings.Fixed.Trim
                   (Line_Number'Image (Part), Ada.Strings.Both), 3, '0');
      return Ada.Strings.Fixed.Trim
               (Line_Number'Image (Whole), Ada.Strings.Both) & "." & Frac;
   end Image;

   function Image (L : Modification_Level) return String is
      Digits_Of : constant String := Modification_Level'Image (L);
   begin
      if L = No_Level then
         return "none";
      end if;
      --  Two digits, as ISPF writes them: 01, not 1.
      if L < 10 then
         return "0" & Digits_Of (Digits_Of'Last);
      end if;
      return Digits_Of (Digits_Of'First + 1 .. Digits_Of'Last);
   end Image;

   function Integer_Image (N : Line_Number) return String is
   begin
      if N = No_Number then
         return "none";
      end if;
      --  A number with thousandths is shown with them even here: the scheme
      --  says it should not have any, and swallowing them would hide a datum
      --  rather than report it.
      if N mod 1000 /= 0 then
         return Image (N);
      end if;
      return Ada.Strings.Fixed.Trim
               (Line_Number'Image (N / 1000), Ada.Strings.Both);
   end Integer_Image;

   function Shown (S : Source'Class; Index : Positive) return String is
      N : constant Line_Number := Sequence_Number_Of (S, Index);
   begin
      if N = No_Number then
         --  Dots the width of the form this source uses, so that a line with
         --  no number sits in the same column as the numbers around it.
         return (if Fractional_Numbers (S) then "........" else "......");
      end if;
      return (if Fractional_Numbers (S) then Image (N) else Integer_Image (N));
   end Shown;

   function Value (S : String) return Line_Number is
      Dot   : constant Natural := Ada.Strings.Fixed.Index (S, ".");
      Text  : constant String :=
        Ada.Strings.Fixed.Trim (S, Ada.Strings.Both);
      Whole : Line_Number := 0;
      Part  : Line_Number := 0;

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
            """" & S & """ is not a line number (iiii.fff or iiii)");
      end Reject;

   begin
      if Dot = 0 then
         if not Digits_Only (Text) then
            Reject;
         end if;
         Whole := Line_Number'Value (Text);
      else
         declare
            Left  : constant String := Text (Text'First .. Dot - 1);
            Right : constant String := Text (Dot + 1 .. Text'Last);
         begin
            if not Digits_Only (Left) or else Right'Length > 3 then
               Reject;
            end if;
            Whole := Line_Number'Value (Left);
            if Right'Length > 0 then
               if not Digits_Only (Right) then
                  Reject;
               end if;
               --  "5" means .500, not .005: thousandths are padded right.
               Part := Line_Number'Value
                         (Ada.Strings.Fixed.Head (Right, 3, '0'));
            end if;
         end;
      end if;

      if Whole > 99_999 then
         Diagnostics.Fail
           (Not_A_Number'Identity,
            """" & S & """ is over 99999.999, the largest line number");
      end if;
      return Whole * 1000 + Part;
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
