--  devcheck.adb -- read the device descriptions in a directory and say what
--  dcf/device-description.md refuses about them.
--
--      devcheck <directory> [name ...]
--      devcheck --show <directory> <name>
--
--  With no name it checks every .dev file in the directory. --show prints one
--  description's fields with the file each came from, which is the
--  --show-device of the specification's section 2.2.
--
--  Exit status: 0 where nothing is refused, 1 where something is, 2 where the
--  command itself was wrong.
--
--  Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
--  (Shmuel), 29 December 2026. License: MIT, with the repository.

with Ada.Command_Line;  use Ada.Command_Line;
with Ada.Directories;   use Ada.Directories;
with Ada.Strings.Fixed; use Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;       use Ada.Text_IO;
with Ada.Exceptions;
with Device_Default;
with Diagnostics;
with Devices;           use Devices;

procedure Devcheck is

   Suffix : constant String := ".dev";

   function Pad (Text : String; Width : Positive) return String is
     (if Text'Length >= Width then Text else Text & (Width - Text'Length) * " ");

   procedure Usage is
   begin
      Put_Line ("devcheck: a directory of .dev files is wanted");
      Put_Line ("usage: devcheck <directory> [name ...]"
                & "  |  devcheck --show <directory> <name>"
                & "  |  devcheck --default"
                & "  |  devcheck --load <directory> <name>"
                & "  |  devcheck --geometry <directory> <name>"
                & "  |  devcheck --ask <directory> <name> <field>");
      Set_Exit_Status (2);
   end Usage;

   Show      : Boolean := False;
   Load_It   : Boolean := False;
   Geometry  : Boolean := False;
   Ask       : Boolean := False;
   First_Arg : Positive := 1;

   --  The chain is the option repeated, one library each, in the order
   --  searched: no separator character, because a colon is a drive letter on
   --  Windows, a semicolon is a shell metacharacter on POSIX and a comma is
   --  legal in a file name (device-description.md section 3). A bare
   --  directory is a chain of one, which is the common case.
   Parts : array (1 .. Argument_Count + 1) of Unbounded_String;
   Last  : Natural := 0;
begin
   if Argument_Count = 0 then
      Usage;
      return;
   end if;

   --  Which description is used when no device is named, and the platform
   --  whose body said so. It is a build-time choice, so this prints what the
   --  program it is part of would take, not what the machine running it is.
   if Argument (1) = "--default" then
      Put_Line (Device_Default.Name & " (the default on "
                & Device_Default.Platform & ")");
      return;
   end if;

   --  Options first, in any order: --show, and --path once per part of the
   --  chain. First_Arg is left at the first argument that is not an option.
   while First_Arg <= Argument_Count
     and then Argument (First_Arg)'Length > 2
     and then Argument (First_Arg) (1 .. 2) = "--"
   loop
      if Argument (First_Arg) = "--show" then
         Show := True;
         First_Arg := First_Arg + 1;
      elsif Argument (First_Arg) = "--load" then
         Load_It := True;
         First_Arg := First_Arg + 1;
      elsif Argument (First_Arg) = "--geometry" then
         Geometry := True;
         First_Arg := First_Arg + 1;
      elsif Argument (First_Arg) = "--ask" then
         Ask := True;
         First_Arg := First_Arg + 1;
      elsif Argument (First_Arg) = "--path"
        and then First_Arg < Argument_Count
      then
         Last := Last + 1;
         Parts (Last) := To_Unbounded_String (Argument (First_Arg + 1));
         First_Arg := First_Arg + 2;
      else
         Put_Line ("devcheck: " & Argument (First_Arg) & " is not an option"
                   & " of this command");
         Set_Exit_Status (2);
         return;
      end if;
   end loop;

   if Argument_Count < First_Arg and then Last = 0 then
      Usage;
      return;
   end if;

   declare
      Path : constant Search_Path :=
        (if Last = 0 then [1 => Devices.Dir (Argument (First_Arg))]
         else Search_Path (Parts (1 .. Last)));
      --  Where the chain came from --path, every remaining argument is a
      --  name; where it was a bare directory, that directory was the first
      --  of them.
      Name_Start : constant Positive :=
        (if Last = 0 then First_Arg + 1 else First_Arg);
      Named : constant Natural := Argument_Count - Name_Start + 1;
   begin
      for Part of Path loop
         declare
            Dir : constant String := To_String (Part);
         begin
            if not Exists (Dir) or else Kind (Dir) /= Directory then
               Put_Line ("devcheck: " & Dir & " is not a directory");
               Set_Exit_Status (2);
               return;
            end if;
         end;
      end loop;

      --  One field, asked the way the formatter asks it. A field the
      --  description does not state is reported and never invented.
      if Ask then
         if Named /= 2 then
            Put_Line ("devcheck: --ask wants a description and a field");
            Set_Exit_Status (2);
            return;
         end if;
         declare
            D     : Description;
            Field : constant String := Argument (Name_Start + 1);
         begin
            Load (D, Argument (Name_Start), Path);
            declare
               M : constant Measurement := Measure (D, Field);
            begin
               Put_Line (Field & " " & M.Size'Image & " " & M.Unit'Image);
            end;
         exception
            when E : Devices.Device_Error =>
               Put_Line (Diagnostics.Text_Of (E));
               Set_Exit_Status (1);
         end;
         return;
      end if;

      --  What the formatter asks a device for: typed, so that a page is a
      --  size and a unit rather than "13.2i" to be parsed again
      --  (design.md section 4.1).
      if Geometry then
         if Named /= 1 then
            Put_Line ("devcheck: --geometry wants the name of one"
                      & " description");
            Set_Exit_Status (2);
            return;
         end if;
         declare
            D : Description;
         begin
            Load (D, Argument (Name_Start), Path);
            Put_Line ("class " & Class_Of (D)'Image);
            declare
               W : constant Measurement := Measure (D, "page-width");
               L : constant Measurement := Measure (D, "page-length");
            begin
               Put_Line ("page-width " & W.Size'Image & " " & W.Unit'Image);
               Put_Line ("page-length " & L.Size'Image & " " & L.Unit'Image);
            end;
            Put_Line ("lines-inch " & Count_Of (D, "lines-inch")'Image);
            Put_Line ("reorder " & (if May_Reorder (D) then "yes" else "no"));
            if Class_Of (D) = Page then
               declare
                  F : constant Font_List := Fonts (D);
               begin
                  Put_Line ("fonts" & F'Length'Image);
                  for Name of F loop
                     Put_Line ("  font " & To_String (Name));
                  end loop;
               end;
            end if;
         exception
            when E : Devices.Device_Error =>
               Put_Line (Diagnostics.Text_Of (E));
               Set_Exit_Status (1);
         end;
         return;
      end if;

      --  Ask for the device as a formatter does, and print what a handler
      --  would see. The whole text comes from the diagnostics service: an
      --  exception message holds 200 characters here, and a description
      --  wrong in three ways has more than that to say.
      if Load_It then
         if Named /= 1 then
            Put_Line ("devcheck: --load wants the name of one description");
            Set_Exit_Status (2);
            return;
         end if;
         declare
            D : Description;
         begin
            Load (D, Argument (Name_Start), Path);
            Put_Line ("loaded " & Argument (Name_Start) & ", class "
                      & Value (D, "class"));
         exception
            when E : Devices.Device_Error =>
               Put_Line (Diagnostics.Text_Of (E));
               Put_Line ("message alone would have been"
                         & Ada.Exceptions.Exception_Message (E)'Length'Image
                         & " characters");
               Set_Exit_Status (1);
         end;
         return;
      end if;

      if Show then
         if Named /= 1 then
            Put_Line ("devcheck: --show wants the name of one description");
            Set_Exit_Status (2);
            return;
         end if;
         declare
            D : Description;
            Name : constant String := Argument (Name_Start);
         begin
            Read (D, Name, Path);
            if Refusal_Count (D) > 0 then
               for I in 1 .. Refusal_Count (D) loop
                  Put_Line ("refused: " & Refusal (D, I));
               end loop;
               Set_Exit_Status (1);
               return;
            end if;
            for I in 1 .. Shadowing_Count (D) loop
               Put_Line ("shadowed: " & Shadowing (D, I));
            end loop;
            Put_Line ("device " & Name & ", class " & Value (D, "class"));
            if Index (Chain (D), "->") > 0 then
               Put_Line ("  like: " & Chain (D));
            end if;
            for I in 1 .. Field_Count (D) loop
               declare
                  F : constant String := Field_Name (D, I);
               begin
                  Put_Line ("  " & Pad (F, 18) & Pad (Value (D, F), 30)
                            & "(from " & Origin (D, F) & ")");
               end;
            end loop;
         end;
         return;
      end if;

      --  Which descriptions another in this directory is like: a base is
      --  partial on purpose, so completeness is asked of the devices built on
      --  it. Naming a base as your device is still refused, by Load.
      declare
         Bases   : Unbounded_String;
         Names   : Unbounded_String;
         Count   : Natural := 0;
         Refused : Natural := 0;

         function Is_Base (Name : String) return Boolean is
           (Index (To_String (Bases), " " & Name & " ") > 0);

         procedure One (Name : String) is
            D : Description;
         begin
            Count := Count + 1;
            Read (D, Name, Path);
            if Refusal_Count (D) > 0 and then Is_Base (Name) then
               declare
                  As_Base : Description;
               begin
                  Read (As_Base, Name, Path, As_Base => True);
                  if Refusal_Count (As_Base) = 0 then
                     Put_Line ("ok " & Name
                               & " (a base: complete enough for what is built"
                               & " on it, and not a device on its own)");
                     return;
                  end if;
               end;
            end if;
            --  Shadowing is not a refusal: a site's own 1403 in front of
            --  ours is what a chain is for. It is never silent either.
            for I in 1 .. Shadowing_Count (D) loop
               Put_Line ("shadowed: " & Shadowing (D, I));
            end loop;
            if Refusal_Count (D) = 0 then
               Put_Line ("ok " & Name);
            else
               Refused := Refused + 1;
               Put_Line ("REFUSED " & Name);
               for I in 1 .. Refusal_Count (D) loop
                  Put_Line ("    " & Refusal (D, I));
               end loop;
            end if;
         end One;

         Search : Search_Type;
         Item   : Directory_Entry_Type;
      begin
         --  Every name the chain holds, each once: a name in two parts is
         --  one description, the first part's, and the other is reported as
         --  shadowed when it is read.
         Bases := To_Unbounded_String (" ");
         for Part of Path loop
            Start_Search (Search, To_String (Part), "*" & Suffix);
            while More_Entries (Search) loop
               Get_Next_Entry (Search, Item);
               declare
                  Simple : constant String := Simple_Name (Item);
                  Name   : constant String :=
                    Simple (Simple'First .. Simple'Last - Suffix'Length);
               begin
                  if Index (To_String (Names), " " & Name & " ") = 0 then
                     Append (Names, Name & " ");
                  end if;
               end;
            end loop;
            End_Search (Search);
         end loop;

         --  The like of each file, read from the file itself, since the
         --  resolved description does not keep it.
         for Part of Path loop
            Start_Search (Search, To_String (Part), "*" & Suffix);
            while More_Entries (Search) loop
            Get_Next_Entry (Search, Item);
            declare
               File : File_Type;
            begin
               Open (File, In_File, Full_Name (Item));
               while not End_Of_File (File) loop
                  declare
                     Line : constant String := Get_Line (File);
                     Hash : constant Natural := Index (Line, "#");
                     Text : constant String :=
                       Trim ((if Hash = 0 then Line
                              else Line (Line'First .. Hash - 1)),
                             Ada.Strings.Both);
                     Eq   : constant Natural := Index (Text, "=");
                  begin
                     if Eq > 0
                       and then Trim (Text (Text'First .. Eq - 1),
                                      Ada.Strings.Both) = "like"
                     then
                        Append
                          (Bases,
                           Trim (Text (Eq + 1 .. Text'Last),
                                 Ada.Strings.Both) & " ");
                     end if;
                  end;
               end loop;
               Close (File);
            end;
            end loop;
            End_Search (Search);
         end loop;

         if Named = 0 then
            declare
               List  : constant String := To_String (Names);
               First : Positive := List'First;
            begin
               while First <= List'Last loop
                  declare
                     Last : Natural := Index (List (First .. List'Last), " ");
                  begin
                     if Last = 0 then
                        Last := List'Last + 1;
                     end if;
                     if Last > First then
                        One (List (First .. Last - 1));
                     end if;
                     First := Last + 1;
                  end;
               end loop;
            end;
            if Count = 0 then
               Put_Line ("devcheck: no .dev file in the chain");
               Set_Exit_Status (2);
               return;
            end if;
         else
            for I in Name_Start .. Argument_Count loop
               One (Argument (I));
            end loop;
         end if;

         Put_Line (Count'Image & " description(s)," & Refused'Image
                   & " refused");
         if Refused > 0 then
            Set_Exit_Status (1);
         end if;
      end;
   end;
end Devcheck;
