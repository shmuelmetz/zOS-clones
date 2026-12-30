--  devices.adb -- the body of the device description reader.
--
--  Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
--  (Shmuel), 29 December 2026. License: MIT, with the repository.
--
--  nl says what delimits a line and carriage-control says whether a control
--  byte heads one; they are independent, because the output is a file either
--  way (Shmuel, 29 December 2026: "an output stream to a printer is still
--  going to a file"). An ANSI print file on a byte-stream system is a control
--  character in the first column of a line that ends with a line feed. What
--  is exclusive is how a line is overprinted: the control byte or the
--  backspace, never both.

with Ada.Characters.Handling; use Ada.Characters.Handling;
with Diagnostics;
with Ada.Directories;
with Ada.Strings.Fixed;       use Ada.Strings.Fixed;
with Ada.Strings;            use Ada.Strings;
with Ada.Text_IO;

package body Devices is

   Suffix : constant String := ".dev";

   --  Every field, the classes that take it, and the shape of its value.
   --  "enum" values follow the shape, separated by blanks.
   type Known_Field is record
      Name    : access constant String;
      Classes : access constant String;  --  "all", or class names
      Shape   : access constant String;  --  enum, count, measure, name, list, text
      Values  : access constant String;
   end record;

   F_Class  : aliased constant String := "class";
   F_Like   : aliased constant String := "like";
   F_Lines  : aliased constant String := "lines-inch";
   F_PW     : aliased constant String := "page-width";
   F_PL     : aliased constant String := "page-length";
   F_LL     : aliased constant String := "line-length";
   F_Bind   : aliased constant String := "bind";
   F_Top    : aliased constant String := "top";
   F_Bottom : aliased constant String := "bottom";
   F_Left   : aliased constant String := "left";
   F_Right  : aliased constant String := "right";
   F_Cols   : aliased constant String := "columns";
   F_Rot    : aliased constant String := "rotation";
   F_Dir    : aliased constant String := "direction";
   F_Fonts  : aliased constant String := "fonts";
   F_Reord  : aliased constant String := "reorder";
   F_CP     : aliased constant String := "code-page";
   F_NL     : aliased constant String := "nl";
   F_BS     : aliased constant String := "bs";
   F_CC     : aliased constant String := "carriage-control";
   F_Res    : aliased constant String := "resolution";
   F_Int    : aliased constant String := "intended";

   C_All  : aliased constant String := "all";
   C_Line : aliased constant String := "line";
   C_Page : aliased constant String := "page";
   C_LP   : aliased constant String := "line page";
   C_LN   : aliased constant String := "line none";

   S_Enum : aliased constant String := "enum";
   S_Cnt  : aliased constant String := "count";
   S_Meas : aliased constant String := "measure";
   S_Name : aliased constant String := "name";
   S_List : aliased constant String := "list";
   S_Text : aliased constant String := "text";

   V_Class : aliased constant String := "line page none";
   V_Rot   : aliased constant String := "0 90 180 270";
   V_Dir   : aliased constant String := "ltr rtl";
   V_Reord : aliased constant String := "yes no";
   V_NL    : aliased constant String := "cr crlf lf nel nl record";
   V_BS    : aliased constant String := "destructive nondestructive";
   V_CC    : aliased constant String := "ansi machine none";
   V_None  : aliased constant String := "";

   Fields : constant array (Positive range <>) of Known_Field :=
     [(F_Class'Access,  C_All'Access,  S_Enum'Access, V_Class'Access),
      (F_Like'Access,   C_All'Access,  S_Name'Access, V_None'Access),
      (F_Lines'Access,  C_LP'Access,   S_Cnt'Access,  V_None'Access),
      (F_PW'Access,     C_LP'Access,   S_Meas'Access, V_None'Access),
      (F_PL'Access,     C_LP'Access,   S_Meas'Access, V_None'Access),
      (F_LL'Access,     C_Line'Access, S_Meas'Access, V_None'Access),
      (F_Bind'Access,   C_LP'Access,   S_Meas'Access, V_None'Access),
      (F_Top'Access,    C_LP'Access,   S_Meas'Access, V_None'Access),
      (F_Bottom'Access, C_LP'Access,   S_Meas'Access, V_None'Access),
      (F_Left'Access,   C_LP'Access,   S_Meas'Access, V_None'Access),
      (F_Right'Access,  C_LP'Access,   S_Meas'Access, V_None'Access),
      (F_Cols'Access,   C_Page'Access, S_Cnt'Access,  V_None'Access),
      (F_Rot'Access,    C_Page'Access, S_Enum'Access, V_Rot'Access),
      (F_Dir'Access,    C_All'Access,  S_Enum'Access, V_Dir'Access),
      (F_Fonts'Access,  C_Page'Access, S_List'Access, V_None'Access),
      (F_Reord'Access,  C_All'Access,  S_Enum'Access, V_Reord'Access),
      (F_CP'Access,     C_LN'Access,   S_Name'Access, V_None'Access),
      (F_NL'Access,     C_Line'Access, S_Enum'Access, V_NL'Access),
      (F_BS'Access,     C_Line'Access, S_Enum'Access, V_BS'Access),
      (F_CC'Access,     C_Line'Access, S_Enum'Access, V_CC'Access),
      (F_Res'Access,    C_Page'Access, S_Cnt'Access,  V_None'Access),
      (F_Int'Access,    C_All'Access,  S_Text'Access, V_None'Access)];

   --  What each class must state. The specification says a description states
   --  every field its class requires and does not enumerate them, so this is
   --  the reading, in one place where it can be read and argued with.
   --  code-page is not required of a page device while devices/README.md's
   --  question about it is open, and resolution is wanted only where a
   --  renderer needs it. A line device's bs is added by Check, since whether
   --  it is required depends on the device's carriage-control.
   function Required (Class : String) return String is
     (if Class = "line" then
         "class lines-inch page-width page-length line-length bind top "
         & "bottom left right direction reorder code-page nl carriage-control"
      elsif Class = "page" then
         "class lines-inch page-width page-length bind top bottom left "
         & "right columns rotation direction fonts reorder"
      elsif Class = "none" then "class direction reorder code-page"
      else "class");

   function Units return String is ("i cm mm p c l");
   function EBCDIC_Pages return String is ("037 1047");

   ------------------------------------------------------------------
   --  Small helpers
   ------------------------------------------------------------------

   function Clean (S : String) return String is (Trim (S, Both));

   function Lower (S : String) return String is (To_Lower (S));

   --  Whether Word appears in List, which is blank-separated.
   function In_List (Word, List : String) return Boolean is
      First : Positive := List'First;
   begin
      if Word = "" then
         return False;
      end if;
      while First <= List'Last loop
         declare
            Last : Natural := Index (List (First .. List'Last), " ");
         begin
            if Last = 0 then
               Last := List'Last + 1;
            end if;
            if List (First .. Last - 1) = Word then
               return True;
            end if;
            First := Last + 1;
         end;
      end loop;
      return False;
   end In_List;

   function Find (Name : String) return Natural is
   begin
      for I in Fields'Range loop
         if Fields (I).Name.all = Name then
            return I;
         end if;
      end loop;
      return 0;
   end Find;

   --  The unit a measurement carries, or "" where it carries none. Longest
   --  unit first, so that cm is not read as the m of nothing.
   function Measure_Unit (Value : String) return String is
      Try : constant array (1 .. 6) of Unbounded_String :=
        [To_Unbounded_String ("cm"), To_Unbounded_String ("mm"),
         To_Unbounded_String ("i"), To_Unbounded_String ("p"),
         To_Unbounded_String ("c"), To_Unbounded_String ("l")];
   begin
      for Unit of Try loop
         declare
            U : constant String := To_String (Unit);
         begin
         if Value'Length > U'Length
           and then Value (Value'Last - U'Length + 1 .. Value'Last) = U
         then
            declare
               Number : constant String :=
                 Value (Value'First .. Value'Last - U'Length);
               Seen_Digit : Boolean := False;
               Seen_Point : Boolean := False;
            begin
               for C of Number loop
                  if Is_Digit (C) then
                     Seen_Digit := True;
                  elsif C = '.' and then not Seen_Point then
                     Seen_Point := True;
                  else
                     return "";
                  end if;
               end loop;
               if Seen_Digit then
                  return U;
               end if;
               return "";
            end;
         end if;
         end;
      end loop;
      return "";
   end Measure_Unit;

   function Is_Count (Value : String) return Boolean is
   begin
      if Value'Length = 0 then
         return False;
      end if;
      for C of Value loop
         if not Is_Digit (C) then
            return False;
         end if;
      end loop;
      return True;
   end Is_Count;

   --  The file holding a description, or "" where the path has none: the
   --  first part of the chain that holds the name wins (script-command.md
   --  section 2). Every later part that holds it too is recorded as
   --  shadowed, which is reported and is not a refusal.
   function File_Of
     (Name     : String;
      Path     : Search_Path;
      Shadowed : access String_Vectors.Vector := null) return String
   is
      Winner : Unbounded_String;
   begin
      for D of Path loop
         declare
            Candidate : constant String :=
              Ada.Directories.Compose (To_String (D), Name & Suffix);
         begin
            if Ada.Directories.Exists (Candidate) then
               if Winner = Null_Unbounded_String then
                  Winner := To_Unbounded_String (Candidate);
                  exit when Shadowed = null;
               elsif Shadowed /= null then
                  Shadowed.Append
                    (Name & ": " & Candidate & " is shadowed by "
                     & To_String (Winner));
               end if;
            end if;
         end;
      end loop;
      return To_String (Winner);
   end File_Of;

   function Short (Path : String) return String is
     (Ada.Directories.Simple_Name (Path));

   ------------------------------------------------------------------
   --  Reading one file
   ------------------------------------------------------------------

   procedure Read_File
     (Path     : String;
      Fields   : out Field_Maps.Map;
      Order    : out String_Vectors.Vector;
      Refusals : in out String_Vectors.Vector)
   is
      use Ada.Text_IO;
      File : File_Type;
      N    : Natural := 0;
   begin
      Fields := Field_Maps.Empty_Map;
      Order  := String_Vectors.Empty_Vector;
      Open (File, In_File, Path);
      while not End_Of_File (File) loop
         declare
            Line : constant String := Get_Line (File);
            Hash : constant Natural := Index (Line, "#");
            Body_Text : constant String :=
              Clean (if Hash = 0 then Line else Line (Line'First .. Hash - 1));
            Equals : Natural;
         begin
            N := N + 1;
            if Body_Text /= "" then
               Equals := Index (Body_Text, "=");
               if Equals = 0 then
                  Refusals.Append
                    (Short (Path) & ", line" & N'Image & ": """ & Body_Text
                     & """ is not name = value");
               else
                  declare
                     Name : constant String :=
                       Lower (Clean (Body_Text (Body_Text'First .. Equals - 1)));
                     Value : constant String :=
                       Clean (Body_Text (Equals + 1 .. Body_Text'Last));
                  begin
                     if Fields.Contains (Name) then
                        Refusals.Append
                          (Short (Path) & ", line" & N'Image & ": " & Name
                           & " is stated twice");
                     end if;
                     Fields.Include (Name, Value);
                     Order.Append (Name);
                  end;
               end if;
            end if;
         end;
      end loop;
      Close (File);
   exception
      when others =>
         if Is_Open (File) then
            Close (File);
         end if;
         Refusals.Append (Short (Path) & " could not be read");
   end Read_File;

   ------------------------------------------------------------------
   --  Resolving the chain
   ------------------------------------------------------------------

   procedure Resolve
     (Into : in out Description;
      Name : String;
      Path : Search_Path)
   is
      type Level is record
         Name   : Unbounded_String;
         File   : Unbounded_String;
         Fields : Field_Maps.Map;
         Order  : String_Vectors.Vector;
      end record;
      Levels  : array (1 .. Max_Like_Depth) of Level;
      Count   : Natural := 0;
      Current : Unbounded_String := To_Unbounded_String (Name);
   begin
      loop
         if Count = Max_Like_Depth then
            Into.Refusals.Append
              ("the like chain from " & Name & " is deeper than"
               & Max_Like_Depth'Image & ": " & Chain (Into));
            exit;
         end if;
         for I in 1 .. Count loop
            if Levels (I).Name = Current then
               Into.Refusals.Append
                 ("the like chain from " & Name & " is a cycle: "
                  & Chain (Into) & " -> " & To_String (Current));
               return;
            end if;
         end loop;
         declare
            Found : constant String :=
              File_Of (To_String (Current), Path, Into.Shadowed'Access);
         begin
            if Found = "" then
               if To_String (Current) = Name then
                  Into.Refusals.Append
                    ("no description named " & Name & " in the path searched");
               else
                  Into.Refusals.Append
                    (To_String (Current)
                     & ", named by like, is in no directory searched");
               end if;
               exit;
            end if;
            Count := Count + 1;
            Levels (Count).Name := Current;
            Levels (Count).File := To_Unbounded_String (Found);
            Read_File (Found, Levels (Count).Fields, Levels (Count).Order,
                       Into.Refusals);
            Into.Links.Append (To_String (Current));
            if not Levels (Count).Fields.Contains ("like") then
               exit;
            end if;
            Current :=
              To_Unbounded_String (Levels (Count).Fields.Element ("like"));
         end;
      end loop;

      --  Base first, so that what a description states wins over what it is
      --  like.
      for I in reverse 1 .. Count loop
         for Field of Levels (I).Order loop
            if Field /= "like" then
               Into.Fields.Include (Field, Levels (I).Fields.Element (Field));
               --  The whole path, not the simple name: with a chain of
               --  more than one part two files are called 1403.dev, and
               --  "why is this page 8.5 inches wide" is answered by the one
               --  that was read (device-description.md section 2.2).
               Into.Origins.Include (Field, To_String (Levels (I).File));
               if not Into.Order.Contains (Field) then
                  Into.Order.Append (Field);
               end if;
            end if;
         end loop;
      end loop;
   end Resolve;

   ------------------------------------------------------------------
   --  Checking
   ------------------------------------------------------------------

   procedure Check (D : in out Description; Name : String; As_Base : Boolean) is
      Class : constant String := Value (D, "class");
      CC    : constant String := Value (D, "carriage-control");

      procedure Refuse (Text : String) is
      begin
         D.Refusals.Append (Text);
      end Refuse;

      function Where (Field : String) return String is
        (if Origin (D, Field) = "" then Name & Suffix else Origin (D, Field));
   begin
      if Class = "" then
         Refuse (Name & ": no class is stated, and every field is of a class");
         return;
      end if;

      for Field of D.Order loop
         declare
            I     : constant Natural := Find (Field);
            Value : constant String := Devices.Value (D, Field);
         begin
            if I = 0 then
               Refuse (Where (Field) & ": " & Field
                       & " is not a field of any device");
            else
               if Fields (I).Classes.all /= "all"
                 and then not In_List (Class, Fields (I).Classes.all)
               then
                  Refuse (Where (Field) & ": " & Field
                          & " is not a field of a " & Class & " device");
               elsif Fields (I).Shape.all = "enum"
                 and then not In_List (Value, Fields (I).Values.all)
               then
                  Refuse (Where (Field) & ": " & Field & " = " & Value
                          & " is not one of: " & Fields (I).Values.all);
               elsif Fields (I).Shape.all = "count"
                 and then not Is_Count (Value)
               then
                  Refuse (Where (Field) & ": " & Field & " = " & Value
                          & " is not a count");
               elsif Fields (I).Shape.all = "list" then
                  --  A list is names separated by commas, blanks around a
                  --  name not significant. What a name may be is the
                  --  renderer's to define (device-description.md 2.1), so
                  --  only the shape of the list is held to here.
                  declare
                     First : Positive := Value'First;
                     Items : Natural := 0;
                  begin
                     if Value = "" then
                        Refuse (Where (Field) & ": " & Field
                                & " is empty, and a list names at least one");
                     else
                        while First <= Value'Last loop
                           declare
                              Last : Natural :=
                                Index (Value (First .. Value'Last), ",");
                           begin
                              if Last = 0 then
                                 Last := Value'Last + 1;
                              end if;
                              if Trim (Value (First .. Last - 1), Both) = ""
                              then
                                 Refuse (Where (Field) & ": " & Field & " = "
                                         & Value & " has an empty name in it");
                              else
                                 Items := Items + 1;
                              end if;
                              First := Last + 1;
                           end;
                        end loop;
                        if Items = 0 then
                           Refuse (Where (Field) & ": " & Field & " = " & Value
                                   & " names nothing");
                        end if;
                     end if;
                  end;
               elsif Fields (I).Shape.all = "measure" then
                  declare
                     Unit : constant String := Measure_Unit (Value);
                  begin
                     if Unit = "" then
                        Refuse (Where (Field) & ": " & Field & " = " & Value
                                & " carries no unit; a measurement takes one"
                                & " of: " & Units);
                     elsif Unit = "c" and then Class /= "line" then
                        Refuse (Where (Field) & ": " & Field & " = " & Value
                                & " is in character cells, which a " & Class
                                & " device has none of");
                     end if;
                  end;
               end if;
            end if;
         end;
      end loop;

      --  How this device overprints. Where a control byte heads each line it
      --  does the overprinting, and a bs beside it says the same thing twice
      --  and differently; where there is none, bs is how a line is
      --  underscored, and the device must say which it is.
      if Class = "line" and then CC /= "" and then CC /= "none"
        and then Value (D, "bs") /= ""
      then
         Refuse (Where ("bs") & ": bs = " & Value (D, "bs")
                 & " and carriage-control = " & CC
                 & " are two ways to overprint a line, and this device states"
                 & " both");
      end if;

      if not As_Base then
         declare
            Wanted : constant String :=
              Required (Class)
              & (if Class = "line" and then CC = "none" then " bs" else "");
            First  : Positive := Wanted'First;
         begin
            while First <= Wanted'Last loop
               declare
                  Last : Natural := Index (Wanted (First .. Wanted'Last), " ");
               begin
                  if Last = 0 then
                     Last := Wanted'Last + 1;
                  end if;
                  declare
                     Field : constant String := Wanted (First .. Last - 1);
                  begin
                     if Field /= "" and then Value (D, Field) = "" then
                        Refuse (Name & Suffix & ": " & Field
                                & " is required of a " & Class
                                & " device and is stated nowhere in "
                                & Chain (D));
                     end if;
                  end;
                  First := Last + 1;
               end;
            end loop;
         end;
      end if;

      if Value (D, "nl") = "nl"
        and then Value (D, "code-page") /= ""
        and then not In_List (Value (D, "code-page"), EBCDIC_Pages)
      then
         Refuse (Where ("nl") & ": nl = nl is the X'15' newline, and code-page"
                 & " = " & Value (D, "code-page") & " is not EBCDIC");
      end if;
   end Check;

   ------------------------------------------------------------------
   --  The interface
   ------------------------------------------------------------------

   procedure Read
     (Into    : out Description;
      Name    : String;
      Path    : Search_Path;
      As_Base : Boolean := False) is
   begin
      Resolve (Into, Name, Path);
      if Natural (Into.Refusals.Length) = 0 then
         Check (Into, Name, As_Base);
      end if;
   end Read;

   procedure Load
     (Into : out Description;
      Name : String;
      Path : Search_Path)
   is
      Message : Unbounded_String;
   begin
      Read (Into, Name, Path);
      if Natural (Into.Refusals.Length) > 0 then
         Message := To_Unbounded_String ("device " & Name & " is refused:");
         for R of Into.Refusals loop
            Append (Message, ASCII.LF & R);
         end loop;
         --  Through the diagnostics service, not "raise ... with": an
         --  exception message holds 200 characters on this compiler, and a
         --  description wrong in three ways has more than that to say. The
         --  run-time would drop the tail, which is where the particulars are
         --  -- the field, the value, the file, the chain searched. Fail
         --  keeps the whole text for Text_Of, and puts what fits into the
         --  exception message for a handler that reads only that.
         Diagnostics.Fail (Device_Error'Identity, To_String (Message));
      end if;
   end Load;

   function Refusal_Count (Of_Description : Description) return Natural is
     (Natural (Of_Description.Refusals.Length));

   function Refusal (Of_Description : Description; N : Positive) return String is
     (Of_Description.Refusals.Element (N));

   function Shadowing_Count (Of_Description : Description) return Natural is
     (Natural (Of_Description.Shadowed.Length));

   function Shadowing (Of_Description : Description; N : Positive) return String is
     (Of_Description.Shadowed.Element (N));

   function Value (Of_Description : Description; Field : String) return String is
     (if Of_Description.Fields.Contains (Field)
      then Of_Description.Fields.Element (Field) else "");

   function Origin (Of_Description : Description; Field : String) return String is
     (if Of_Description.Origins.Contains (Field)
      then Of_Description.Origins.Element (Field) else "");

   function Field_Count (Of_Description : Description) return Natural is
     (Natural (Of_Description.Order.Length));

   function Field_Name (Of_Description : Description; N : Positive) return String is
     (Of_Description.Order.Element (N));

   ------------------------------------------------------------------
   --  What the formatter asks (design.md section 4.1)
   ------------------------------------------------------------------

   --  A field the formatter asks for and the description did not state is a
   --  mistake to report, never a value to invent: nothing is defaulted
   --  (specification, section 4).
   procedure Want (Of_Description : Description; Field : String) is
   begin
      if Value (Of_Description, Field) = "" then
         Diagnostics.Fail
           (Device_Error'Identity,
            "the device was asked for " & Field
            & " and its description does not state it; the chain read was "
            & Chain (Of_Description));
      end if;
   end Want;

   function Class_Of (Of_Description : Description) return Device_Class is
      Stated : constant String := Value (Of_Description, "class");
   begin
      Want (Of_Description, "class");
      if Stated = "line" then
         return Line;
      elsif Stated = "page" then
         return Page;
      elsif Stated = "none" then
         return Self_Paginating;
      end if;
      Diagnostics.Fail
        (Device_Error'Identity,
         "the device's class is " & Stated & ", which is not line, page or"
         & " none; its description is " & Origin (Of_Description, "class"));
   end Class_Of;

   function Measure
     (Of_Description : Description; Field : String) return Measurement
   is
      Stated : constant String := Value (Of_Description, Field);
   begin
      Want (Of_Description, Field);
      declare
         Unit   : constant String := Measure_Unit (Stated);
         Number : constant String :=
           Stated (Stated'First .. Stated'Last - Unit'Length);
      begin
         if Unit = "" then
            Diagnostics.Fail
              (Device_Error'Identity,
               Field & " = " & Stated & " carries no unit; a measurement"
               & " takes one of: " & Units & ". Its description is "
               & Origin (Of_Description, Field));
         end if;
         return (Size => Amount'Value (if Number (Number'First) = '.'
                                       then "0" & Number else Number),
                 Unit => (if Unit = "i" then Inch
                          elsif Unit = "cm" then Centimetre
                          elsif Unit = "mm" then Millimetre
                          elsif Unit = "p" then Point
                          elsif Unit = "c" then Cell
                          else Line_Unit));
      end;
   end Measure;

   function Count_Of
     (Of_Description : Description; Field : String) return Natural
   is
      Stated : constant String := Value (Of_Description, Field);
   begin
      Want (Of_Description, Field);
      if not Is_Count (Stated) then
         Diagnostics.Fail
           (Device_Error'Identity,
            Field & " = " & Stated & " is not a count; its description is "
            & Origin (Of_Description, Field));
      end if;
      return Natural'Value (Stated);
   end Count_Of;

   function May_Reorder (Of_Description : Description) return Boolean is
   begin
      Want (Of_Description, "reorder");
      return Value (Of_Description, "reorder") = "yes";
   end May_Reorder;

   function Fonts (Of_Description : Description) return Font_List is
      Stated : constant String := Value (Of_Description, "fonts");
      Names  : String_Vectors.Vector;
      First  : Positive := Stated'First;
   begin
      Want (Of_Description, "fonts");
      while First <= Stated'Last loop
         declare
            Last : Natural := Index (Stated (First .. Stated'Last), ",");
         begin
            if Last = 0 then
               Last := Stated'Last + 1;
            end if;
            Names.Append (Trim (Stated (First .. Last - 1), Both));
            First := Last + 1;
         end;
      end loop;
      return Result : Font_List (1 .. Natural (Names.Length)) do
         for I in Result'Range loop
            Result (I) := To_Unbounded_String (Names.Element (I));
         end loop;
      end return;
   end Fonts;

   function Chain (Of_Description : Description) return String is
      Text : Unbounded_String;
   begin
      for Link of Of_Description.Links loop
         if Text /= Null_Unbounded_String then
            Append (Text, " -> ");
         end if;
         Append (Text, Link);
      end loop;
      return To_String (Text);
   end Chain;

end Devices;
