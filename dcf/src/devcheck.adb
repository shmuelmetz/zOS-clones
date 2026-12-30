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
with Device_Default;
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
                & "  |  devcheck --default");
      Set_Exit_Status (2);
   end Usage;

   Show      : Boolean := False;
   First_Arg : Positive := 1;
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

   if Argument (1) = "--show" then
      Show := True;
      First_Arg := 2;
   end if;

   if Argument_Count < First_Arg then
      Usage;
      return;
   end if;

   declare
      Dir  : constant String := Argument (First_Arg);
      Path  : constant Search_Path (1 .. 1) := [1 => Devices.Dir (Dir)];
      Named : constant Natural := Argument_Count - First_Arg;
   begin
      if not Exists (Dir) or else Kind (Dir) /= Directory then
         Put_Line ("devcheck: " & Dir & " is not a directory");
         Set_Exit_Status (2);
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
            Name : constant String := Argument (First_Arg + 1);
         begin
            Read (D, Name, Path);
            if Refusal_Count (D) > 0 then
               for I in 1 .. Refusal_Count (D) loop
                  Put_Line ("refused: " & Refusal (D, I));
               end loop;
               Set_Exit_Status (1);
               return;
            end if;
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
         Bases := To_Unbounded_String (" ");
         Start_Search (Search, Dir, "*" & Suffix);
         while More_Entries (Search) loop
            Get_Next_Entry (Search, Item);
            declare
               Simple : constant String := Simple_Name (Item);
               Name   : constant String :=
                 Simple (Simple'First .. Simple'Last - Suffix'Length);
            begin
               Append (Names, Name & " ");
            end;
         end loop;
         End_Search (Search);

         --  The like of each file, read from the file itself, since the
         --  resolved description does not keep it.
         Start_Search (Search, Dir, "*" & Suffix);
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
               Put_Line ("devcheck: no .dev file in " & Dir);
               Set_Exit_Status (2);
               return;
            end if;
         else
            for I in First_Arg + 1 .. Argument_Count loop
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
