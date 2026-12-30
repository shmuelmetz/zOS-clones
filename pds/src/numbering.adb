--  Numbering -- body. See numbering.ads.

with Diagnostics;
with Ada.Characters.Handling;

package body Numbering is

   use type Members.Record_Format;

   function Standard_Field (Format : Members.Record_Format;
                            Length : Natural) return Field
   is
   begin
      case Format is
         when Members.Fixed =>
            --  The last eight columns of the record. A record shorter than
            --  the field has nowhere to put a number.
            if Length < 9 then
               Diagnostics.Fail
                 (Unknown_Placement'Identity,
                  "the standard field is the last eight columns, and a" &
                  " record of" & Natural'Image (Length) &
                  " octets has no room for it beside data");
            end if;
            return Field'(First => Length - 7, Last => Length);

         when Members.Variable =>
            --  The first eight columns: on a variable-length record there is
            --  no fixed last column to count back from.
            return Field'(First => 1, Last => 8);

         when Members.Unspecified | Members.Undefined =>
            Diagnostics.Fail
              (Unknown_Placement'Identity,
               "the standard field is the last eight columns of a" &
               " fixed-length record and the first eight of a" &
               " variable-length one, and this member's record format is " &
               Members.Record_Format'Image (Format));
      end case;
   end Standard_Field;

   --  The number's own columns inside the standard field: six digits where
   --  the member carries statistics, because the last two columns are then
   --  the line's modification level (SC19-3621-70).
   function Number_Field (Format          : Members.Record_Format;
                          Length          : Natural;
                          With_Statistics : Boolean) return Field
   is
      Whole : constant Field := Standard_Field (Format, Length);
   begin
      if not With_Statistics then
         return Whole;
      end if;
      return Field'(First => Whole.First,
                    Last  => Whole.Last - Level_Digits);
   end Number_Field;

   function Level_Field (Format          : Members.Record_Format;
                         Length          : Natural;
                         With_Statistics : Boolean) return Field
   is
      Whole : constant Field := Standard_Field (Format, Length);
   begin
      if not With_Statistics then
         --  No level: an empty field, said as First past Last rather than as
         --  a column nobody should read.
         return Field'(First => Whole.Last, Last => Whole.Last - 1);
      end if;
      return Field'(First => Whole.Last - Level_Digits + 1,
                    Last  => Whole.Last);
   end Level_Field;

   function Field_Of (K      : Kind;
                      Format : Members.Record_Format;
                      Length : Natural) return Field
   is
   begin
      case K is
         when ISPF_Standard | ISPF_Both =>
            return Standard_Field (Format, Length);
         when ISPF_Cobol =>
            return Cobol_Field;
         when Unnumbered | Wylbur =>
            raise Constraint_Error with
              Kind'Image (K) & " numbering has no field in the record";
      end case;
   end Field_Of;

   function Image (K : Kind) return String is
     (case K is
         when Unnumbered    => "none",
         when ISPF_Standard => "std",
         when ISPF_Cobol    => "cob",
         when ISPF_Both     => "stdcob",
         when Wylbur        => "wylbur");

   function Value (S : String) return Kind is
      Lower : constant String := Ada.Characters.Handling.To_Lower (S);
   begin
      if Lower = "none" or else Lower = "off" then
         return Unnumbered;
      elsif Lower = "std" then
         return ISPF_Standard;
      elsif Lower = "cob" or else Lower = "cobol" then
         return ISPF_Cobol;
      elsif Lower = "stdcob" or else Lower = "std cob" then
         return ISPF_Both;
      elsif Lower = "wylbur" then
         return Wylbur;
      else
         Diagnostics.Fail
           (Unknown_Numbering'Identity,
            """" & S & """ is not a numbering; it is one of none, std," &
            " cob, stdcob, wylbur");
         return Unnumbered;
      end if;
   end Value;

end Numbering;
