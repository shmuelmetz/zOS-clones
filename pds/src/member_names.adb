--  Member_Names -- body. See member_names.ads.

with Ada.Exceptions;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with Ada.Strings.Fixed;
with Ada.Wide_Wide_Characters.Handling;

package body Member_Names is

   package UTF renames Ada.Strings.UTF_Encoding;

   --  The three mainframe characters and the underscore, allowed anywhere.
   function Is_Allowed_Mark (C : Wide_Wide_Character) return Boolean is
     (C = '#' or else C = '$' or else C = '@' or else C = '_');

   --  A code point as U+XXXX, for a message about a character that may not
   --  be printable on the terminal it is read on.
   function Hex (C : Wide_Wide_Character) return String is
      Digits_16 : constant String := "0123456789ABCDEF";
      Value     : Natural := Wide_Wide_Character'Pos (C);
      Text      : String (1 .. 8);
      Last      : Natural := Text'Last;
   begin
      if Value = 0 then
         return "0000";
      end if;
      while Value > 0 loop
         Text (Last) := Digits_16 (Digits_16'First + Value mod 16);
         Value := Value / 16;
         Last := Last - 1;
      end loop;
      declare
         Shown : constant String := Text (Last + 1 .. Text'Last);
      begin
         --  Four digits at least, as code points are written.
         return (if Shown'Length >= 4 then Shown
                 else Ada.Strings.Fixed.Tail (Shown, 4, '0'));
      end;
   end Hex;

   function Why_Invalid (Name : String) return String is
   begin
      if Name'Length = 0 then
         return "a member name cannot be empty";
      end if;

      declare
         Wide : constant Wide_Wide_String :=
           Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Decode (Name);
         At_Char : Natural := 0;
      begin
         for C of Wide loop
            At_Char := At_Char + 1;
            if not Ada.Wide_Wide_Characters.Handling.Is_Alphanumeric (C)
              and then not Is_Allowed_Mark (C)
            then
               return "character" &
                 Ada.Strings.Fixed.Trim
                   (Natural'Image (At_Char), Ada.Strings.Both) &
                 " of """ & Name & """ is U+" & Hex (C) &
                 ", and a member name takes Unicode letters and digits," &
                 " #, $, @ and _ only";
            end if;
         end loop;
         return "";
      end;
   exception
      when UTF.Encoding_Error =>
         --  A name that is not UTF-8 is not a name: it would be written to
         --  the entry file and read back as something else.
         return """" & Name & """ is not well-formed UTF-8";
   end Why_Invalid;

   function Is_Valid (Name : String) return Boolean is
     (Why_Invalid (Name) = "");

   procedure Check (Name : String) is
      Why : constant String := Why_Invalid (Name);
   begin
      if Why /= "" then
         Ada.Exceptions.Raise_Exception (Bad_Name'Identity, Why);
      end if;
   end Check;

end Member_Names;
