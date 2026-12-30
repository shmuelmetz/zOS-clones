--  code_pages.adb -- see code_pages.ads for the rules this body keeps.
--  Written with LLM assistance from Claude (Opus 5), 27 December 2026.

with Ada.Text_IO;
with Diagnostics;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;
with Ada.Directories;
with Ada.Characters.Handling;

package body Code_Pages is

   --  A code point written as the Unicode standard writes it: hexadecimal,
   --  upper case, at least four digits. Code_Point'Image gives decimal with a
   --  leading blank -- "U+ 8364" for the euro, which names no code point a
   --  reader can look up, and reads as a typing slip rather than as a number
   --  in another base. Found on 30 December 2026 by the first test that
   --  called To_Octet instead of running cpconv.
   function Written (C : Code_Point) return String is
      Digits_Of : constant String := "0123456789ABCDEF";
      Left      : Code_Point := C;
      Text      : String (1 .. 8);
      First     : Natural := Text'Last + 1;
   begin
      loop
         First := First - 1;
         Text (First) := Digits_Of (Natural (Left mod 16) + 1);
         Left := Left / 16;
         exit when Left = 0 or else First = Text'First;
      end loop;
      while Text'Last - First + 1 < 4 loop
         First := First - 1;
         Text (First) := '0';
      end loop;
      return Text (First .. Text'Last);
   end Written;

   function Hex_Value (S : String; Where : String) return Code_Point is
      Result : Code_Point := 0;
   begin
      if S'Length = 0 then
         Diagnostics.Fail
           (Malformed'Identity,
            Where & ": a hexadecimal number was expected");
      end if;
      for C of S loop
         declare
            Upper : constant Character := Ada.Characters.Handling.To_Upper (C);
            Digit : Code_Point;
         begin
            case Upper is
               when '0' .. '9' => Digit := Character'Pos (Upper) - Character'Pos ('0');
               when 'A' .. 'F' => Digit := 10 + Character'Pos (Upper) - Character'Pos ('A');
               when others =>
                  Diagnostics.Fail
                    (Malformed'Identity,
                     Where & ": """ & S & """ is not a hexadecimal number");
            end case;
            Result := Result * 16 + Digit;
         end;
      end loop;
      return Result;
   end Hex_Value;

   function Load (Name : String; Table_Directory : String) return Page_Access is
      File_Name : constant String :=
        Ada.Directories.Compose (Table_Directory, Name, "tbl");
      File      : Ada.Text_IO.File_Type;
      Result    : constant Page_Access :=
        new Page'(Name_Length => Name'Length,
                  Page_Name   => Name,
                  Forward     => [others => No_Code_Point],
                  Reverse_Map => [others => (0, False)]);
      Seen      : array (Octet) of Boolean := [others => False];
      Line_No   : Natural := 0;
   begin
      if not Ada.Directories.Exists (File_Name) then
         Diagnostics.Fail
           (Not_Found'Identity,
            "no table for code page " & Name & ": " & File_Name & " does not exist");
      end if;

      Ada.Text_IO.Open (File, Ada.Text_IO.In_File, File_Name);

      --  The table's architectural level, which is part of the structure and
      --  not a comment on it (Shmuel, 28 December 2026: "in all visible major
      --  data structures, include an architectural level", and "part of the
      --  structure itself"). A reader that met a level it does not know would
      --  otherwise read the lines by guesswork; this says so instead, naming
      --  both levels.
      declare
         First : constant String :=
           (if Ada.Text_IO.End_Of_File (File) then ""
            else Ada.Strings.Fixed.Trim
                   (Ada.Strings.Fixed.Trim
                      (Ada.Text_IO.Get_Line (File),
                       Ada.Strings.Maps.To_Set (ASCII.CR),
                       Ada.Strings.Maps.To_Set (ASCII.CR)),
                    Ada.Strings.Both));
         Mark  : constant String := "zosclones-codepage-table";
      begin
         Line_No := 1;
         if First'Length <= Mark'Length
           or else First (First'First .. First'First + Mark'Length - 1) /= Mark
         then
            Ada.Text_IO.Close (File);
            Diagnostics.Fail
              (Malformed'Identity,
               File_Name & " does not begin with its architectural level: a" &
                  " code page table starts with """ & Mark & " " &
                  Ada.Strings.Fixed.Trim (Natural'Image (Table_Level),
                                          Ada.Strings.Both) & """");
         end if;
         declare
            Stated : constant String :=
              Ada.Strings.Fixed.Trim
                (First (First'First + Mark'Length .. First'Last),
                 Ada.Strings.Both);
         begin
            if Stated /= Ada.Strings.Fixed.Trim
                           (Natural'Image (Table_Level), Ada.Strings.Both)
            then
               Ada.Text_IO.Close (File);
               Diagnostics.Fail
                 (Malformed'Identity,
                  File_Name & " is a code page table of level """ & Stated &
                     """, and this build reads level" &
                     Natural'Image (Table_Level) & " only");
            end if;
         end;
      end;

      while not Ada.Text_IO.End_Of_File (File) loop
         declare
            Line  : constant String := Ada.Text_IO.Get_Line (File);
            Where : constant String :=
              File_Name & " line" & Natural'Image (Line_No + 1);
            --  Trim takes spaces and tabs; a carriage return is neither, and
            --  a table written on Windows carries one at the end of every
            --  line. Read on a POSIX system -- from a shared drive, a thumb
            --  drive or a working tree copied across -- such a file would
            --  otherwise be refused at its first mapping, with the CR
            --  counted as part of the code point: "0000" is not a
            --  hexadecimal number. A table is text, and both line endings
            --  are text (Shmuel, 28 December 2026: "windoze is not the only
            --  platform").
            Trimmed : constant String :=
              Ada.Strings.Fixed.Trim
                (Ada.Strings.Fixed.Trim
                   (Line, Ada.Strings.Maps.To_Set (ASCII.CR),
                    Ada.Strings.Maps.To_Set (ASCII.CR)),
                 Ada.Strings.Both);
            Space : Natural;
         begin
            Line_No := Line_No + 1;
            if Trimmed'Length = 0 or else Trimmed (Trimmed'First) = '#' then
               goto Continue;
            end if;
            Space := Ada.Strings.Fixed.Index (Trimmed, " ");
            if Space = 0 then
               Diagnostics.Fail
                 (Malformed'Identity,
                  Where & ": expected a octet and a code point, found """
                     & Trimmed & """");
            end if;
            declare
               B_Text : constant String :=
                 Trimmed (Trimmed'First .. Space - 1);
               C_Text : constant String :=
                 Ada.Strings.Fixed.Trim (Trimmed (Space + 1 .. Trimmed'Last),
                                         Ada.Strings.Both);
               B_Val  : constant Code_Point := Hex_Value (B_Text, Where);
               B      : Octet;
            begin
               if B_Val > 16#FF# then
                  Diagnostics.Fail
                    (Malformed'Identity,
                     Where & ": " & B_Text & " is not a octet");
               end if;
               B := Octet (B_Val);
               if Seen (B) then
                  Diagnostics.Fail
                    (Malformed'Identity,
                     Where & ": octet " & B_Text & " appears twice");
               end if;
               Seen (B) := True;
               if C_Text = "undefined" then
                  Result.Forward (B) := No_Code_Point;
               else
                  declare
                     C : constant Code_Point := Hex_Value (C_Text, Where);
                  begin
                     Result.Forward (B) := C;
                     if C <= 16#FFFF# and then not Result.Reverse_Map (C).Present
                     then
                        Result.Reverse_Map (C) := (B, True);
                     end if;
                  end;
               end if;
            end;
            <<Continue>>
         end;
      end loop;
      Ada.Text_IO.Close (File);

      for B in Octet'Range loop
         if not Seen (B) then
            --  In hex, because the table file itself writes its octets in
            --  hex: "the table has no line for octet 161" sends a reader
            --  looking for a line that is written A1. Raised through Fail,
            --  so that a long file name does not push the octet past the
            --  200 characters an exception message holds.
            Diagnostics.Fail
              (Malformed'Identity,
               File_Name & ": the table has no line for octet "
               & Written (Code_Point (B)));
         end if;
      end loop;

      return Result;
   end Load;

   function Name (Of_Page : Page) return String is (Of_Page.Page_Name);

   function To_Code_Point (Of_Page : Page; B : Octet) return Code_Point is
     (Of_Page.Forward (B));

   function Is_Undefined (Of_Page : Page; B : Octet) return Boolean is
     (Of_Page.Forward (B) = No_Code_Point);

   function Is_Represented (Of_Page : Page; C : Code_Point) return Boolean is
     (C <= 16#FFFF# and then Of_Page.Reverse_Map (C).Present);

   function To_Octet (Of_Page : Page; C : Code_Point) return Octet is
   begin
      if not Is_Represented (Of_Page, C) then
         Diagnostics.Fail
           (Not_Represented'Identity,
            "code point U+" & Written (C)
               & " has no octet in code page " & Of_Page.Page_Name);
      end if;
      return Of_Page.Reverse_Map (C).B;
   end To_Octet;

end Code_Pages;
