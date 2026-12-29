--  Libraries -- body. See libraries.ads for what this is and whose
--  specification it follows.

with Ada.Directories;
with Ada.Text_IO;
with Ada.Calendar.Formatting;
with Ada.Characters.Handling;
with Ada.Strings.Fixed;
with Diagnostics;
with Ada.Unchecked_Deallocation;
with Ada.Streams.Stream_IO;
with File_Attributes;
with Volume_Geometry;
with Members; use Members;

with Numbering;
with Member_Names;

package body Libraries.PDS is

   Separator : constant Character := '|';
   Absent    : constant String    := ".";   --  a field that is not known

   function Lower (S : String) return String
     renames Ada.Characters.Handling.To_Lower;

   function No_Attributes return Member_Attributes is
      Fresh : Member_Attributes;
      --  Never assigned, and that is the point: the record's own defaults
      --  say "not known" for every field. Warning turned off for this one
      --  object rather than for the unit.
      pragma Warnings (Off, Fresh);
   begin
      return Fresh;   --  every component takes its default: not known
   end No_Attributes;

   function Same_Name (A, B : String) return Boolean is
     (Lower (A) = Lower (B));

   procedure Free is new Ada.Unchecked_Deallocation
     (Member_Array, Member_Array_Access);

   --------------------------------------------------------------------
   --  Growing the member table
   --------------------------------------------------------------------

   procedure Reserve (L : in out Handle; Needed : Natural) is
      Bigger : Member_Array_Access;
   begin
      if L.Entries /= null and then L.Entries'Length >= Needed then
         return;
      end if;
      Bigger := new Member_Array (1 .. Natural'Max (Needed * 2, 16));
      if L.Entries /= null then
         Bigger (1 .. L.Used) := L.Entries (1 .. L.Used);
         Free (L.Entries);
      end if;
      L.Entries := Bigger;
   end Reserve;

   --  A file's octets as they are. One copy of this: a member's content and
   --  a generation's are the same question asked of different files.
   function Whole_File (Path : String) return String is
      File : Ada.Streams.Stream_IO.File_Type;
   begin
      Ada.Streams.Stream_IO.Open
        (File, Ada.Streams.Stream_IO.In_File, Path);
      declare
         use Ada.Streams;
         Length : constant Stream_IO.Count := Stream_IO.Size (File);
         Buffer : Stream_Element_Array (1 .. Stream_Element_Offset (Length));
         Last   : Stream_Element_Offset;
         Text   : String (1 .. Natural (Length));
      begin
         Stream_IO.Read (File, Buffer, Last);
         Stream_IO.Close (File);
         for I in 1 .. Natural (Last) loop
            Text (I) := Character'Val (Buffer (Stream_Element_Offset (I)));
         end loop;
         return Text (1 .. Natural (Last));
      end;
   exception
      when others =>
         if Ada.Streams.Stream_IO.Is_Open (File) then
            Ada.Streams.Stream_IO.Close (File);
         end if;
         raise;
   end Whole_File;

   --  Is this the name of a generation file rather than of a member? The
   --  test is on the shape alone: ".G" and two digits at the end. Open needs
   --  it before it reads the directory, so it is declared here.
   --  The file a member of this name would be in. Member_Path answers only
   --  for a member the library has; adding one needs the path first.
   function Member_File_Path (L : Handle; Name : String) return String is
     (Ada.Directories.Compose (L.Path, Name));

   --  A GENERATION IS NAMED BY WHEN IT WAS MADE, NOT BY WHERE IT SITS
   --  (Shmuel, 28 December 2026: "refactor so library copy is not
   --  necessary"). The number in the name rises and is never reused:
   --  ALPHA.G0007 was made after ALPHA.G0006, whatever either is now called
   --  in the counting. Which is to say that making a generation costs ONE
   --  RENAME and no copy of anything, and nothing has to be shifted, so
   --  there is no chain to be left half walked and nothing to stage.
   --
   --  Until 28 December 2026 the number was the position -- ALPHA.G01 was
   --  the newest -- so every push renamed every generation down a place and
   --  copied the current member to G01. An entry file of level 2 or less
   --  still names them that way; it is read as it stands and converted at
   --  the first write (Convert_Generation_Names).

   --  The number in a generation file's name, or 0 where the name is not
   --  one of ours.
   function Generation_Sequence (Simple : String) return Natural is
      Dot : constant Natural :=
        Ada.Strings.Fixed.Index (Simple, ".G", Ada.Strings.Backward);
      N   : Natural := 0;
   begin
      if Dot = 0 or else Dot + 2 > Simple'Last then
         return 0;
      end if;
      for I in Dot + 2 .. Simple'Last loop
         if Simple (I) not in '0' .. '9' then
            return 0;
         end if;
         N := N * 10 + (Character'Pos (Simple (I)) - Character'Pos ('0'));
      end loop;
      return N;
   end Generation_Sequence;

   --  The generation files of one member, by their numbers. Answers how many
   --  there are, and the Nth in rising order of number through Sequence_At:
   --  the caller says which end is the newest, because an entry file of
   --  level 2 counted from the other one.
   procedure Scan_Generations
     (L      : Handle;
      Member : String;
      Count  : out Natural;
      Lowest : out Natural;
      Highest : out Natural)
   is
      use Ada.Directories;
      Search : Search_Type;
      Item   : Directory_Entry_Type;
   begin
      Count := 0;
      Lowest := Natural'Last;
      Highest := 0;
      if not Exists (L.Path) then
         Lowest := 0;
         return;
      end if;
      Start_Search (Search, L.Path, Member & ".G*",
                    [Ordinary_File => True, others => False]);
      while More_Entries (Search) loop
         Get_Next_Entry (Search, Item);
         declare
            N : constant Natural := Generation_Sequence (Simple_Name (Item));
         begin
            if N /= 0 then
               Count := Count + 1;
               if N < Lowest then
                  Lowest := N;
               end if;
               if N > Highest then
                  Highest := N;
               end if;
            end if;
         end;
      end loop;
      End_Search (Search);
      if Count = 0 then
         Lowest := 0;
      end if;
   end Scan_Generations;

   --  The number of the Back'th newest generation of a member, or 0 where
   --  there is no such generation. Newest is the highest number, except
   --  under the old positional naming, where it is the lowest.
   function Generation_Number (L : Handle; Member : String; Back : Positive)
      return Natural
   is
      use Ada.Directories;
      Search : Search_Type;
      Item   : Directory_Entry_Type;
      Bound  : Natural := (if L.Positional_Generations then 0
                           else Natural'Last);
      Chosen : Natural := 0;
   begin
      --  Walk in from the newest end Back times. The numbers are few -- a
      --  library keeps what its definition allows -- so this costs less than
      --  holding them.
      for Step in 1 .. Back loop
         Chosen := 0;
         if not Exists (L.Path) then
            return 0;
         end if;
         Start_Search (Search, L.Path, Member & ".G*",
                       [Ordinary_File => True, others => False]);
         while More_Entries (Search) loop
            Get_Next_Entry (Search, Item);
            declare
               N : constant Natural :=
                 Generation_Sequence (Simple_Name (Item));
            begin
               if N /= 0 then
                  if L.Positional_Generations then
                     if N > Bound and then (Chosen = 0 or else N < Chosen) then
                        Chosen := N;
                     end if;
                  else
                     if N < Bound and then N > Chosen then
                        Chosen := N;
                     end if;
                  end if;
               end if;
            end;
         end loop;
         End_Search (Search);
         exit when Chosen = 0;
         Bound := Chosen;
      end loop;
      return Chosen;
   end Generation_Number;

   --  The name a generation number makes. Four digits is the width a new one
   --  is written in; a number past 9999 simply takes more, since the name is
   --  read as a number and not as a fixed field.
   --  The file that holds generation number N, whatever width its name was
   --  written in: a level-2 library wrote two digits and this one writes
   --  four, and a number read out of a name must find its way back to that
   --  same name. Only a name for a NEW generation is built from the number
   --  alone, by Generation_File_Named below.
   function Generation_Path_Of (L : Handle; Member : String; N : Positive)
      return String
   is
      use Ada.Directories;
      Search : Search_Type;
      Item   : Directory_Entry_Type;
      Found  : Natural := 0;
      Answer : String (1 .. 4096);
      Last   : Natural := 0;
   begin
      if not Exists (L.Path) then
         return Member_File_Path (L, Member & ".G-none");
      end if;
      Start_Search (Search, L.Path, Member & ".G*",
                    [Ordinary_File => True, others => False]);
      while More_Entries (Search) loop
         Get_Next_Entry (Search, Item);
         declare
            Simple : constant String := Simple_Name (Item);
         begin
            if Generation_Sequence (Simple) = N then
               Found := Found + 1;
               Last := Simple'Length;
               Answer (1 .. Last) := Simple;
            end if;
         end;
      end loop;
      End_Search (Search);
      if Found = 0 then
         return Member_File_Path (L, Member & ".G-none");
      end if;
      return Member_File_Path (L, Answer (1 .. Last));
   end Generation_Path_Of;

   function Generation_File_Named (L : Handle; Member : String; N : Positive)
      return String
   is
      Digits_Of : constant String :=
        Ada.Strings.Fixed.Trim (Positive'Image (N), Ada.Strings.Both);
      Padding   : constant String :=
        (case Digits_Of'Length is
            when 1 => "000", when 2 => "00", when 3 => "0", when others => "");
   begin
      return Member_File_Path (L, Member & ".G" & Padding & Digits_Of);
   end Generation_File_Named;

   function Generation_File (L : Handle; Name : String; Back : Positive)
      return String
   is
      N : constant Natural := Generation_Number (L, Name, Back);
   begin
      --  A name that cannot exist, where there is no such generation: the
      --  callers all ask Exists of what they get back.
      if N = 0 then
         return Member_File_Path (L, Name & ".G-none");
      end if;
      return Generation_Path_Of (L, Name, N);
   end Generation_File;

   --  How many the library's definition says to keep, the current copy
   --  included. 0 and 1 both mean "the current copy only".
   function Generations_Kept (L : Handle) return Natural is
     (if L.Max_Gens < 1 then 1 else L.Max_Gens);

   --  Any number of digits, not two: a generation made since 28 December
   --  2026 is numbered by when it was made and the number only rises, so the
   --  name is as long as the number needs. Open passes over these and so
   --  refuses none of them as a member name.
   function Is_Generation_Name (Name : String) return Boolean is
      Mark : constant Natural :=
        Ada.Strings.Fixed.Index (Name, ".G", Ada.Strings.Backward);
   begin
      if Mark = 0 or else Mark + 2 > Name'Last then
         return False;
      end if;
      for I in Mark + 2 .. Name'Last loop
         if Name (I) not in '0' .. '9' then
            return False;
         end if;
      end loop;
      --  Two digits at least, so that a member called X.G1 -- which member
      --  names do not allow anyway -- could never be mistaken for one.
      return Name'Last - (Mark + 1) >= 2;
   end Is_Generation_Name;

   function Find (L : Handle; Name : String) return Natural is
   begin
      for I in 1 .. L.Used loop
         if Same_Name (L.Entries (I).Name.all, Name) then
            return I;
         end if;
      end loop;
      return 0;
   end Find;

   procedure Add
     (L        : in out Handle;
      Name     : String;
      Attr     : Member_Attributes;
      In_Entry : Boolean;
      On_Disk  : Boolean)
   is
      At_Index : constant Natural := Find (L, Name);
   begin
      --  A name the library writes down is a member name by Shmuel's rule of
      --  25 December 2026: Unicode letters and digits, #, $, @, _ and
      --  nothing else (member_names.ads). A file in the directory whose name
      --  is not one is not a member, and saying so names the file.
      Member_Names.Check (Name);

      if At_Index /= 0 then
         --  Already known: fill in what the other source adds.
         if In_Entry then
            L.Entries (At_Index).Attr := Attr;
            L.Entries (At_Index).In_Entry := True;
         end if;
         if On_Disk then
            L.Entries (At_Index).On_Disk := True;
            --  The size is derived from the file, and the entry file does
            --  not record it, so the scan's figure is the only one there is:
            --  it must survive the merge with what the entry said.
            if Attr.Octet_Length /= 0 then
               L.Entries (At_Index).Attr.Octet_Length := Attr.Octet_Length;
            end if;
         end if;
         return;
      end if;
      Reserve (L, L.Used + 1);
      L.Used := L.Used + 1;
      L.Entries (L.Used) :=
        (Name     => new String'(Name),
         Attr     => Attr,
         In_Entry => In_Entry,
         On_Disk  => On_Disk);
   end Add;

   --------------------------------------------------------------------
   --  Fields of a directory entry line
   --------------------------------------------------------------------

   function Field (Line : String; N : Positive) return String is
      First : Positive := Line'First;
      Stop  : Natural;
      Seen  : Natural  := 0;
   begin
      loop
         Stop := Ada.Strings.Fixed.Index
                   (Line (First .. Line'Last), [1 => Separator]);
         if Stop = 0 then
            Stop := Line'Last + 1;
         end if;
         Seen := Seen + 1;
         if Seen = N then
            return Line (First .. Stop - 1);
         end if;
         exit when Stop > Line'Last;
         First := Stop + 1;
      end loop;
      return "";
   end Field;

   procedure Complain
     (Path : String; Line_No : Natural; Text : String) is
   begin
      Diagnostics.Fail
        (Malformed'Identity,
         Path & " line" & Natural'Image (Line_No) & ": " & Text);
   end Complain;

   function Count_Value (S : String; Line_No : Natural; Path : String)
      return Count is
   begin
      if S = Absent or else S'Length = 0 then
         return Unknown_Count;
      end if;
      return Count'Value (S);
   exception
      when Malformed =>
         raise;
      when others =>
         Complain (Path, Line_No, """" & S & """ is not a count");
         return Unknown_Count;
   end Count_Value;

   function Image (C : Count) return String is
     (if C = Unknown_Count then Absent
      else Ada.Strings.Fixed.Trim (Count'Image (C), Ada.Strings.Both));

   function Image (N : Natural) return String is
     (Ada.Strings.Fixed.Trim (Natural'Image (N), Ada.Strings.Both));

   --------------------------------------------------------------------
   --  Reading the directory entry file
   --------------------------------------------------------------------

   --  The header line: the entry-file version, then the library's own
   --  properties as name=value words. An unknown word is a complaint, not
   --  something to pass over: a reader that ignores what it does not know
   --  would silently drop a property a writer meant.
   procedure Parse_Header
     (L       : in out Handle;
      Line    : String;
      Line_No : Positive;
      Path    : String)
   is
      First : Natural := Line'First;
      Word  : Natural := 0;
   begin
      while First <= Line'Last loop
         --  One word at a time, blanks between.
         while First <= Line'Last and then Line (First) = ' ' loop
            First := First + 1;
         end loop;
         exit when First > Line'Last;
         declare
            Stop : Natural := First;
         begin
            while Stop <= Line'Last and then Line (Stop) /= ' ' loop
               Stop := Stop + 1;
            end loop;
            declare
               Item : constant String := Line (First .. Stop - 1);
               Eq   : constant Natural :=
                 Ada.Strings.Fixed.Index (Item, "=");
            begin
               Word := Word + 1;
               if Word = 1 then
                  null;        --  "PDSDIR"
               elsif Word = 2 then
                  --  The version. Version 1 stated allocated= in sectors;
                  --  from version 2 a library is counted in clusters, the
                  --  file system's allocation unit (Shmuel, 28 December
                  --  2026: "Count in clusters"). The number cannot be
                  --  converted, because the sector it was stated in was the
                  --  one the volume presented at the time and this package
                  --  no longer asks for that; so a version 1 allocation is
                  --  carried, reported as stale, and the space it governs is
                  --  not modelled until it is restated. Nothing else in the
                  --  file changed, so members and their entries read as they
                  --  always did.
                  L.Allocation_Stated_In_Sectors := Item = "1";
                  --  Levels 1 and 2 named a generation by its position, so
                  --  the lowest number was the newest. From level 3 the
                  --  number rises with each generation made.
                  L.Positional_Generations := Item = "1" or else Item = "2";
               elsif Eq = 0 then
                  Complain (Path, Line_No,
                            "the header word """ & Item &
                            """ is not name=value");
               elsif Item (Item'First .. Eq - 1) = "lrecl" then
                  L.Default_Len :=
                    Natural'Value (Item (Eq + 1 .. Item'Last));
               elsif Item (Item'First .. Eq - 1) = "maxgens" then
                  L.Max_Gens := Natural'Value (Item (Eq + 1 .. Item'Last));
               elsif Item (Item'First .. Eq - 1) = "allocated" then
                  L.Allocation := Natural'Value (Item (Eq + 1 .. Item'Last));
               elsif Item (Item'First .. Eq - 1) = "cluster" then
                  --  The library's own allocation unit: the cluster of the
                  --  volume it was created on, recorded here so that it
                  --  travels with the library. Copy the library to a volume
                  --  that allocates in 16 KiB and its members still cost
                  --  what they cost where it was made (Shmuel, 28 December
                  --  2026: "The allocation unit is the cluster size when the
                  --  library was created; it does not change if you copy it
                  --  to another device").
                  L.Cluster_Size := Natural'Value (Item (Eq + 1 .. Item'Last));
               elsif Item (Item'First .. Eq - 1) = "dirblocks" then
                  L.Dir_Blocks := Natural'Value (Item (Eq + 1 .. Item'Last));
               elsif Item (Item'First .. Eq - 1) = "wasted" then
                  L.Waste := Natural'Value (Item (Eq + 1 .. Item'Last));
               elsif Item (Item'First .. Eq - 1) = "reuse" then
                  declare
                     Value : constant String := Item (Eq + 1 .. Item'Last);
                  begin
                     if Value = "compress" then
                        L.Policy := Emulate_Compress;
                     elsif Value = "atonce" then
                        L.Policy := Reuse_At_Once;
                     else
                        Complain (Path, Line_No,
                                  "reuse is compress or atonce, not """ &
                                  Value & """");
                     end if;
                  end;
               elsif Item (Item'First .. Eq - 1) = "sectorsize"
                 or else Item (Item'First .. Eq - 1) = "blocksize"
               then
                  --  Not the same word as cluster=. A sector is the
                  --  device's and a block is a record-blocking unit:
                  --  neither is what a library is charged in, and a number
                  --  stated in either would charge members by arithmetic
                  --  nothing performs. The library's own unit is cluster=.
                  Complain (Path, Line_No,
                            "the header states " &
                            Item (Item'First .. Eq - 1) &
                            ", which is nobody's allocation unit: a sector" &
                            " is what the device reads and writes (" &
                            Image (L.Device_Sector) & " octets here)" &
                            " and a block is a record-blocking unit. What a" &
                            " library is charged in is its cluster, which" &
                            " it records as cluster=" &
                            Image (L.Volume_Cluster) & " when it is" &
                            " created and keeps thereafter. Take the word" &
                            " out of the header");
               else
                  Complain (Path, Line_No,
                            "the header names """ &
                            Item (Item'First .. Eq - 1) &
                            """, which this version does not know; it knows" &
                            " lrecl, maxgens, allocated, dirblocks, wasted" &
                            " and reuse");
               end if;
            exception
               when Malformed =>
                  raise;
               when others =>
                  Complain (Path, Line_No,
                            """" & Item & """ has no whole number in it");
            end;
            First := Stop;
         end;
      end loop;
   end Parse_Header;

   procedure Parse_Line
     (L       : in out Handle;
      Line    : String;
      Line_No : Natural;
      Path    : String)
   is
      Name : constant String := Field (Line, 1);
      A    : Member_Attributes;
   begin
      if Name'Length = 0 then
         Complain (Path, Line_No, "no member name");
      end if;

      A.Stats.Version      := Count_Value (Field (Line, 2), Line_No, Path);
      A.Stats.Modification := Count_Value (Field (Line, 3), Line_No, Path);

      declare
         Created : constant String := Field (Line, 4);
         Changed : constant String := Field (Line, 5);
      begin
         if Created /= Absent and then Created'Length > 0 then
            A.Stats.Created := Ada.Calendar.Formatting.Value (Created);
            A.Stats.Has_Created := True;
         end if;
         if Changed /= Absent and then Changed'Length > 0 then
            A.Stats.Changed := Ada.Calendar.Formatting.Value (Changed);
            A.Stats.Has_Changed := True;
         end if;
      exception
         when Malformed =>
            raise;
         when others =>
            Complain (Path, Line_No,
                      """" & Created & """ or """ & Changed &
                      """ is not a date and time (want YYYY-MM-DD HH:MM:SS)");
      end;

      A.Stats.Initial_Lines  := Count_Value (Field (Line, 6), Line_No, Path);
      A.Stats.Current_Lines  := Count_Value (Field (Line, 7), Line_No, Path);
      A.Stats.Modified_Lines := Count_Value (Field (Line, 8), Line_No, Path);

      declare
         User : constant String := Field (Line, 9);
      begin
         if User /= Absent and then User'Length > 0 then
            if User'Length > A.Stats.Userid'Length then
               Complain (Path, Line_No,
                         "userid """ & User & """ is longer than" &
                         Natural'Image (A.Stats.Userid'Length));
            end if;
            A.Stats.Userid (1 .. User'Length) := User;
            A.Stats.Userid_Length := User'Length;
         end if;
      end;

      declare
         Fmt : constant String := Field (Line, 10);
      begin
         if Fmt = "F" then
            A.Format := Fixed;
         elsif Fmt = "V" then
            A.Format := Variable;
         elsif Fmt = "U" then
            A.Format := Undefined;
         elsif Fmt = Absent or else Fmt'Length = 0 then
            A.Format := Unspecified;
         else
            Complain (Path, Line_No,
                      "record format """ & Fmt & """ is not F, V or U");
         end if;
      end;

      declare
         Len : constant String := Field (Line, 11);
      begin
         if Len /= Absent and then Len'Length > 0 then
            A.Length := Natural'Value (Len);
         end if;
      exception
         when Malformed =>
            raise;
         when others =>
            Complain (Path, Line_No,
                      """" & Len & """ is not a record length");
      end;

      declare
         Page : constant String := Field (Line, 12);
         Orig : constant String := Field (Line, 13);
      begin
         if Page /= Absent and then Page'Length > 0 then
            if Page'Length > A.Page'Length then
               Complain (Path, Line_No,
                         "code page name """ & Page & """ is longer than" &
                         Natural'Image (A.Page'Length));
            end if;
            A.Page (1 .. Page'Length) := Page;
            A.Page_Length := Page'Length;
            A.Page_Origin := (if Orig = "default" then Default_Applied
                              else Recorded);
         end if;
      end;

      declare
         Num : constant String := Field (Line, 14);
      begin
         if Num /= Absent and then Num'Length > 0 then
            A.Numbers := Numbering.Value (Num);
         end if;
      exception
         when Numbering.Unknown_Numbering =>
            Complain (Path, Line_No,
                      """" & Num & """ is not a numbering; it is one of" &
                      " none, std, cob, stdcob, wylbur");
      end;

      --  "Has statistics" means the entry says something a file system
      --  cannot: a version, a change time, or a line count.
      A.Has_Stats := A.Stats.Version /= Unknown_Count
                     or else A.Stats.Has_Changed
                     or else A.Stats.Current_Lines /= Unknown_Count;

      Add (L, Name, A, In_Entry => True, On_Disk => False);
   end Parse_Line;

   procedure Read_Code_Page_Attribute (L : in out Handle; Index : Positive);

   procedure Read_Entry_File (L : in out Handle) is
      use Ada.Text_IO;
      Path    : constant String :=
        Ada.Directories.Compose (L.Path, Directory_Entry_Name);
      File    : File_Type;
      Line_No : Natural := 0;
   begin
      if not Ada.Directories.Exists (Path) then
         return;   --  not an error: no member has statistics yet
      end if;
      Open (File, In_File, Path);
      begin
         while not End_Of_File (File) loop
            declare
               Line : constant String := Get_Line (File);
            begin
               Line_No := Line_No + 1;
               if Line'Length = 0 or else Line (Line'First) = '#' then
                  null;   --  blank line or comment
               elsif Line_No = 1
                 and then Line'Length >= Directory_Entry_Name'Length
                 and then Line (Line'First ..
                                Line'First + Directory_Entry_Name'Length - 1)
                          = Directory_Entry_Name
               then
                  Parse_Header (L, Line, Line_No, Path);
               else
                  Parse_Line (L, Line, Line_No, Path);
               end if;
            end;
         end loop;
      exception
         when others =>
            Close (File);
            raise;
      end;
      Close (File);
   end Read_Entry_File;

   --------------------------------------------------------------------
   --  Open
   --------------------------------------------------------------------

   --  What the volume this library sits on says today. Both are read, never
   --  stated by anybody, and a volume that cannot be asked leaves them 0.
   --
   --  The library's own allocation unit is NOT this: it is the cluster of
   --  the volume the library was created on, recorded in its header and
   --  carried with it (Shmuel, 28 December 2026: "The allocation unit is the
   --  cluster size when the library was created; it does not change if you
   --  copy it to another device"). The figures below are what the library is
   --  sitting on now, which is worth reporting beside its own unit and is
   --  what a library that has yet to record one takes.
   --
   --  The reading is a statement and not the initialization of a constant,
   --  because an exception raised while a declaration is elaborated
   --  propagates out of the block the declaration belongs to: a handler
   --  written beside such a declaration never runs.
   procedure Read_Volume_Units (L : in out Handle) is
      Volume : Volume_Geometry.Units;
   begin
      Volume := Volume_Geometry.Of_Path (L.Path);
      L.Device_Sector  := Volume.Sector_Octets;
      L.Volume_Cluster := Volume.Cluster_Octets;
   exception
      when Volume_Geometry.Unknown =>
         L.Device_Sector  := 0;
         L.Volume_Cluster := 0;
   end Read_Volume_Units;

   function Open (Path : String) return Handle is
      use Ada.Directories;
   begin
      if not Exists (Path) or else Kind (Path) /= Directory then
         Diagnostics.Fail
           (Not_A_Library'Identity, Path & " is not a directory");
      end if;

      return L : Handle (Path'Length) do
         L.Path    := Path;
         L.Entries := null;
         L.Used    := 0;

         Read_Volume_Units (L);

         Read_Entry_File (L);

         --  A library created before the unit was recorded, or one being
         --  created now, takes the unit of the volume it is on: that volume
         --  is where it was created. From here on the number travels with
         --  the library, and moving it to a volume that allocates otherwise
         --  does not recharge its members.
         if L.Cluster_Size = 0 then
            L.Cluster_Size := L.Volume_Cluster;
         end if;

         declare
            Search : Search_Type;
            Item   : Directory_Entry_Type;
         begin
            Start_Search (Search, Path, "",
                          [Ordinary_File => True, others => False]);
            while More_Entries (Search) loop
               Get_Next_Entry (Search, Item);
               declare
                  Name : constant String := Simple_Name (Item);
                  None : constant Member_Attributes := No_Attributes;
               begin
                  --  The entry file is not a member, and neither is the
                  --  temporary Save left behind by a crash.
                  if not Same_Name (Name, Directory_Entry_Name)
                    and then not Same_Name
                                   (Name, Directory_Entry_Name & ".new")
                    and then not Is_Generation_Name (Name)
                  then
                     declare
                        Known : Member_Attributes := None;
                     begin
                        --  The size is the one thing the file system does
                        --  know about a member.
                        Known.Octet_Length := Natural (Size (Item));
                        Add (L, Name, Known,
                             In_Entry => False, On_Disk => True);
                     end;
                  end if;
               end;
            end loop;
            End_Search (Search);
         end;

         --  Finally, what each member says about itself. No test for
         --  support first: a member with no attribute and a file system that
         --  can hold none answer alike, so the read is the test.
         for I in 1 .. L.Used loop
            Read_Code_Page_Attribute (L, I);
         end loop;

         L.Dirty := False;
      end return;
   end Open;

   --  A member's own code page, from its extended attribute. The entry file
   --  has already been read, so this fills a gap or reports a disagreement;
   --  it never overrides what the entry file says (framework.md 4.1).
   procedure Read_Code_Page_Attribute (L : in out Handle; Index : Positive) is
      M    : Member_Record renames L.Entries (Index);
      Path : constant String :=
        Ada.Directories.Compose (L.Path, M.Name.all);
      Page : constant String :=
        File_Attributes.Read_Code_Page (Path);
   begin
      if Page'Length = 0 then
         return;                       --  the member carries none
      elsif Page'Length > M.Attr.Attribute_Page'Length then
         return;                       --  not ours; leave it alone
      end if;

      M.Attr.Attribute_Page (1 .. Page'Length) := Page;
      M.Attr.Attribute_Length := Page'Length;

      if M.Attr.Page_Length = 0 then
         --  The entry file says nothing: the member's own answer stands, and
         --  says where it came from.
         M.Attr.Page (1 .. Page'Length) := Page;
         M.Attr.Page_Length := Page'Length;
         M.Attr.Page_Origin := From_Attribute;
      elsif M.Attr.Page (1 .. M.Attr.Page_Length) /= Page then
         M.Attr.Page_Disagrees := True;
      end if;
   exception
      when File_Attributes.Attribute_Error =>
         --  An attribute that exists and cannot be read is a fault, but not
         --  one that should stop a library from opening: it is reported
         --  through the member rather than raised here.
         M.Attr.Page_Disagrees := True;
   end Read_Code_Page_Attribute;

   --------------------------------------------------------------------
   --  Enquiry
   --------------------------------------------------------------------

   overriding function Member_Count (L : Handle) return Natural is (L.Used);

   --  The format, not the class: "library" is what every kind of these is
--  (Shmuel's taxonomy, 27 December 2026), "pds" is what this one is.
   overriding function Kind (L : Handle) return String is ("pds");

   --  A directory library is the working form: it holds everything the data
   --  model names, which is why it is the working form.
   overriding function Cannot_Represent (L : Handle) return String is ("");

   overriding function Statistics_Held (L : Handle) return Statistics_Support
     is (By_Extension);

   overriding function Statistics_Of_Format (L : Handle)
      return Statistics_Fidelity is (All_Kept);

   overriding function Statistics_Mapping (L : Handle) return String is
     ("the entry file PDSDIR, one line a member: version and modification" &
      " as decimal numbers, created and changed as ISO dates with the" &
      " change time to the second, the three line counts as decimal" &
      " numbers, and the userid as up to eight characters");

   overriding function Content (L : Handle; Name : String) return String is
     (Whole_File (Member_Path (L, Name)));

   overriding function Member_Name (L : Handle; Index : Positive)
      return String is
   begin
      if Index > L.Used then
         Diagnostics.Fail
           (Not_Found'Identity,
            L.Path & ": there is no member number" & Positive'Image (Index) &
            "; the library holds" & Natural'Image (L.Used));
      end if;
      return L.Entries (Index).Name.all;
   end Member_Name;

   overriding function Has_Member (L : Handle; Name : String)
      return Boolean is (Find (L, Name) /= 0);

   overriding function Attributes (L : Handle; Name : String)
      return Member_Attributes is
      I : constant Natural := Find (L, Name);
   begin
      if I = 0 then
         Diagnostics.Fail
           (Not_Found'Identity,
            L.Path & " has no member named """ & Name & """");
      end if;
      return L.Entries (I).Attr;
   end Attributes;

   overriding function Canonical_Name (L : Handle; Name : String)
      return String is
      I : constant Natural := Find (L, Name);
   begin
      if I = 0 then
         Diagnostics.Fail
           (Not_Found'Identity,
            L.Path & " has no member named """ & Name & """");
      end if;
      return L.Entries (I).Name.all;
   end Canonical_Name;

   function Member_Path (L : Handle; Name : String) return String is
      I : constant Natural := Find (L, Name);
   begin
      if I = 0 then
         Diagnostics.Fail
           (Not_Found'Identity,
            L.Path & " has no member named """ & Name & """");
      end if;
      return Ada.Directories.Compose (L.Path, L.Entries (I).Name.all);
   end Member_Path;

   function Modified (L : Handle) return Boolean is (L.Dirty);

   --------------------------------------------------------------------
   --  Change and save
   --------------------------------------------------------------------

   procedure Set_Attributes
     (L : in out Handle; Name : String; A : Member_Attributes)
   is
      I : constant Natural := Find (L, Name);
   begin
      if I = 0 then
         Diagnostics.Fail
           (Not_Found'Identity,
            L.Path & " has no member named """ & Name & """");
      end if;
      L.Entries (I).Attr     := A;
      L.Entries (I).In_Entry := True;
      L.Dirty                := True;
   end Set_Attributes;

   function Default_Length (L : Handle) return Natural is (L.Default_Len);

   procedure Set_Default_Length (L : in out Handle; Length : Natural) is
   begin
      L.Default_Len := Length;
      L.Dirty := True;
   end Set_Default_Length;

   function Maximum_Generations (L : Handle) return Natural is (L.Max_Gens);

   procedure Set_Maximum_Generations (L : in out Handle; Kept : Natural) is
   begin
      L.Max_Gens := Kept;
      L.Dirty := True;
   end Set_Maximum_Generations;

   function Length_Of (L : Handle; Name : String) return Natural is
      A : constant Member_Attributes := Attributes (L, Name);
   begin
      --  The member's own length first, then the library's default. Where
      --  neither states one it is not known, and nothing is invented.
      return (if A.Length /= 0 then A.Length else L.Default_Len);
   end Length_Of;

   ------------------------------------------------------------------
   --  Space (see the specification for the design and its reason)
   ------------------------------------------------------------------

   --  A directory block, and what an entry costs in it, as a partitioned
   --  data set counts them: twelve octets of name and pointer, and thirty
   --  more where the member carries ISPF statistics.
   --
   --  No header or macro of ours declares these: the authority is IBM's
   --  documentation of the directory record (DFSMS: Using Data Sets,
   --  "Directory"), which BIBLIOGRAPHY.md cites, and a clean-room rule
   --  keeps vendor source out of this tree (Shmuel, 28 December 2026: "use
   --  official copy, header and macro files rather than magic numbers" --
   --  where there is no official file to use, the manual is named here).
   Directory_Block_Octets : constant := 256;
   Entry_Octets           : constant := 12;
   Statistics_Octets      : constant := 30;

   --  The one wording for "no such member", so the three operations below
   --  cannot drift apart from Member_Path's.
   procedure Not_There (L : Handle; Name : String) is
   begin
      Diagnostics.Fail
        (Not_Found'Identity,
         L.Path & " has no member named """ & Name & """");
   end Not_There;

   function Sector_Octets (L : Handle) return Natural is (L.Device_Sector);

   function Cluster_Octets (L : Handle) return Natural is (L.Cluster_Size);

   function Volume_Cluster_Octets (L : Handle) return Natural is
     (L.Volume_Cluster);

   function Allocated_Clusters (L : Handle) return Natural is (L.Allocation);

   function Allocation_Stale (L : Handle) return Boolean is
     (L.Allocation_Stated_In_Sectors and then L.Allocation /= 0);

   procedure Set_Allocated_Clusters (L : in out Handle; Clusters : Natural) is
   begin
      L.Allocation := Clusters;
      L.Allocation_Stated_In_Sectors := False;
      L.Dirty := True;
   end Set_Allocated_Clusters;

   function Directory_Blocks (L : Handle) return Natural is (L.Dir_Blocks);

   procedure Set_Directory_Blocks (L : in out Handle; Blocks : Natural) is
   begin
      L.Dir_Blocks := Blocks;
      L.Dirty := True;
   end Set_Directory_Blocks;

   function Reuse (L : Handle) return Reuse_Policy is (L.Policy);

   procedure Set_Reuse (L : in out Handle; Policy : Reuse_Policy) is
   begin
      L.Policy := Policy;
      L.Dirty := True;
   end Set_Reuse;

   --  Simulated only where the file system said how it allocates AND the
   --  library states an allocation in that unit: the geometry alone says
   --  nothing about how much room this library is to have, and an allocation
   --  stated in the old unit says nothing this package can use. The device's
   --  sector plays no part -- nothing is charged in sectors -- so a volume
   --  with no device behind it is modelled like any other.
   function Space_Modelled (L : Handle) return Boolean is
     (L.Cluster_Size /= 0
      and then L.Allocation /= 0
      and then not L.Allocation_Stated_In_Sectors);

   --  What a member of this many octets occupies. A file occupies whole
   --  clusters -- that is what the file system takes away from the volume --
   --  the count is given in clusters, which is what the allocation is stated
   --  in. An empty member occupies nothing.
   function Clusters_For (L : Handle; Octets : Natural) return Natural is
   begin
      if L.Cluster_Size = 0 then
         return 0;
      end if;
      --  The rounding itself belongs to the geometry, which is where the
      --  rule lives that a file occupies whole clusters; two copies of that
      --  arithmetic is two answers waiting to differ.
      return Volume_Geometry.Clusters_Occupied
               ((Level          => Volume_Geometry.Units_Level,
                 Cluster_Octets => L.Cluster_Size,
                 Sector_Octets  => L.Device_Sector),
                Octets);
   end Clusters_For;

   --  Derived, from the sizes of the members that are there.
   function Used_Clusters (L : Handle) return Natural is
      Total : Natural := 0;
   begin
      if not Space_Modelled (L) then
         return 0;
      end if;
      for I in 1 .. L.Used loop
         if L.Entries (I).On_Disk then
            Total := Total + Clusters_For (L, L.Entries (I).Attr.Octet_Length);
            --  A generation is a copy, and a copy occupies the library it
            --  is kept in: counting only the current copies would promise
            --  room that is not there.
            for Back in 1 .. Generations_Kept (L) - 1 loop
               declare
                  File : constant String :=
                    Generation_File (L, L.Entries (I).Name.all, Back);
               begin
                  exit when not Ada.Directories.Exists (File);
                  Total := Total + Clusters_For
                    (L, Natural (Ada.Directories.Size (File)));
               end;
            end loop;
         end if;
      end loop;
      return Total;
   end Used_Clusters;

   --  Under the structure this is always 0: a freed cluster goes straight
   --  back to the free list. It is not 0 only while the original's behavior
   --  is being emulated.
   function Wasted_Clusters (L : Handle) return Natural is
     (if Space_Modelled (L) then L.Waste else 0);

   function Free_Clusters (L : Handle) return Natural is
      Taken : constant Natural := Used_Clusters (L) + Wasted_Clusters (L);
   begin
      if not Space_Modelled (L) then
         return 0;
      end if;
      --  An over-full library is not a negative amount of room.
      return (if Taken >= L.Allocation then 0 else L.Allocation - Taken);
   end Free_Clusters;

   function Directory_Octets (L : Handle) return Natural is
     (L.Dir_Blocks * Directory_Block_Octets);

   function Directory_Octets_Used (L : Handle) return Natural is
      Total : Natural := 0;
   begin
      for I in 1 .. L.Used loop
         if L.Entries (I).On_Disk or else L.Entries (I).In_Entry then
            Total := Total + Entry_Octets +
              (if L.Entries (I).Attr.Has_Stats then Statistics_Octets else 0);
         end if;
      end loop;
      return Total;
   end Directory_Octets_Used;

   overriding function Space_Of (L : Handle) return Libraries.Space is
     (if not Space_Modelled (L) then (Level => Libraries.Space_Level, Modelled => False, others => 0)
      else (Level            => Libraries.Space_Level,
            Modelled         => True,
            Unit_Octets      => L.Cluster_Size,
            Allocated_Octets => L.Allocation * L.Cluster_Size,
            Used_Octets      => Used_Clusters (L) * L.Cluster_Size,
            Wasted_Octets    => Wasted_Clusters (L) * L.Cluster_Size,
            Free_Octets      => Free_Clusters (L) * L.Cluster_Size));

   --  The message a user acts on: not "full" but what would make room.
   procedure Check_Data_Space (L : Handle; Needed : Natural; Name : String) is
   begin
      if not Space_Modelled (L) or else Needed <= Free_Clusters (L) then
         return;
      end if;
      --  Only a library emulating the original can be short of room while
      --  holding clusters it has already freed, so only there can a compress
      --  be the answer; under the free list there is nothing to compact.
      Diagnostics.Fail
        (Out_Of_Space'Identity,
         "writing member " & Name & " needs" & Natural'Image (Needed) &
         " clusters of" & Natural'Image (L.Cluster_Size) & " octets;" &
         Natural'Image (Free_Clusters (L)) & " free and" &
         Natural'Image (Wasted_Clusters (L)) & " wasted in" &
         Natural'Image (L.Allocation) & " allocated" &
         (if Wasted_Clusters (L) >= Needed - Free_Clusters (L)
          then ", so a compress would make room"
          elsif Wasted_Clusters (L) > 0
          then ", and a compress would not be enough"
          else ""));
   end Check_Data_Space;

   procedure Check_Directory_Space
     (L : Handle; A : Members.Member_Attributes; Name : String)
   is
      Cost : constant Natural :=
        Entry_Octets + (if A.Has_Stats then Statistics_Octets else 0);
   begin
      if L.Dir_Blocks = 0
        or else Directory_Octets_Used (L) + Cost <= Directory_Octets (L)
      then
         return;
      end if;
      Diagnostics.Fail
        (Directory_Full'Identity,
         "the directory of " & L.Path & " holds" &
         Natural'Image (Directory_Octets (L)) & " octets in" &
         Natural'Image (L.Dir_Blocks) & " blocks," &
         Natural'Image (Directory_Octets_Used (L)) & " of them used; the" &
         " entry for " & Name & " needs" & Natural'Image (Cost) &
         (if A.Has_Stats
          then " of them, thirty being its statistics" else ""));
   end Check_Directory_Space;

   --  Write a member's file, whole, through a temporary renamed over it, so
   --  that a half-written member never passes for a member.
   procedure Write_Member_File (Path : String; Content : String) is
      use type Ada.Streams.Stream_Element_Offset;
      Temporary : constant String := Path & ".new";
      File      : Ada.Streams.Stream_IO.File_Type;
   begin
      Ada.Streams.Stream_IO.Create
        (File, Ada.Streams.Stream_IO.Out_File, Temporary);
      declare
         Image : Ada.Streams.Stream_Element_Array
           (1 .. Ada.Streams.Stream_Element_Offset (Content'Length));
      begin
         for I in 0 .. Content'Length - 1 loop
            Image (Image'First + Ada.Streams.Stream_Element_Offset (I)) :=
              Ada.Streams.Stream_Element
                (Character'Pos (Content (Content'First + I)));
         end loop;
         Ada.Streams.Stream_IO.Write (File, Image);
      end;
      Ada.Streams.Stream_IO.Close (File);
      if Ada.Directories.Exists (Path) then
         Ada.Directories.Delete_File (Path);
      end if;
      Ada.Directories.Rename (Temporary, Path);
   exception
      when others =>
         if Ada.Streams.Stream_IO.Is_Open (File) then
            Ada.Streams.Stream_IO.Close (File);
         end if;
         if Ada.Directories.Exists (Temporary) then
            Ada.Directories.Delete_File (Temporary);
         end if;
         raise;
   end Write_Member_File;

   ------------------------------------------------------------------
   --  Generations
   ------------------------------------------------------------------
   --
   --  A generation lives in a file beside the member, named for it: ALPHA's
   --  first generation is ALPHA.G01. The suffix is not a member name
   --  (member_names.ads admits no dot), which is what makes it safe: no
   --  member can ever collide with a generation file, and Open knows the
   --  pattern and passes over it rather than refusing it.

   function Generation_Count (L : Handle; Name : String) return Natural is
      Found : Natural := 0;
   begin
      if Find (L, Name) = 0 then
         Not_There (L, Name);
      end if;
      --  Counted, not recorded: the files are the fact, and a count in the
      --  entry file could disagree with them. One pass of the directory,
      --  since 28 December 2026: the numbers in the names no longer say
      --  where a generation sits, so there is nothing to walk in order.
      declare
         Lowest, Highest : Natural;
      begin
         Scan_Generations (L, Canonical_Name (L, Name),
                           Found, Lowest, Highest);
      end;
      --  More files than the definition keeps can only be a roll-off that
      --  did not finish; the library holds what it promises and the next
      --  push tidies the rest.
      return Natural'Min (Found, Generations_Kept (L) - 1);
   end Generation_Count;

   procedure No_Generation (L : Handle; Name : String; Back : Positive) is
   begin
      Diagnostics.Fail
        (No_Such_Generation'Identity,
         "member " & Name & " of " & L.Path & " has" &
         Natural'Image (Generation_Count (L, Name)) &
         " generations kept, of" & Natural'Image (Generations_Kept (L) - 1) &
         " the library's definition allows; generation" &
         Positive'Image (Back) & " is not one of them");
   end No_Generation;

   function Generation_Content (L : Handle; Name : String; Back : Positive)
      return String
   is
   begin
      if Back > Generation_Count (L, Name) then
         No_Generation (L, Name, Back);
      end if;
      return Whole_File
        (Generation_File (L, Canonical_Name (L, Name), Back));
   end Generation_Content;

   --  Bring a library's generation names up to level 3: the positional names
   --  become numbered ones, oldest first, so that the order is kept and a
   --  conversion stopped halfway carries on from where it left off (the next
   --  number is always one past the highest already there). Renames only:
   --  nothing is copied and no member's content is read.
   procedure Convert_Generation_Names (L : in out Handle) is
      Keep : constant Natural := Generations_Kept (L);
   begin
      if not L.Positional_Generations then
         return;
      end if;
      for I in 1 .. L.Used loop
         declare
            Member : constant String := L.Entries (I).Name.all;
            Count, Lowest, Highest : Natural;
         begin
            --  From the oldest positional name (the highest number) to the
            --  newest (the lowest), each taking the next number up.
            for Back in reverse 1 .. Keep - 1 loop
               declare
                  Old_Name : constant String := Member_File_Path
                    (L, Member & ".G" & (if Back < 10 then "0" else "") &
                     Ada.Strings.Fixed.Trim
                       (Positive'Image (Back), Ada.Strings.Both));
               begin
                  if Ada.Directories.Exists (Old_Name)
                    and then Generation_Sequence
                               (Ada.Directories.Simple_Name (Old_Name)) < 100
                  then
                     Scan_Generations (L, Member, Count, Lowest, Highest);
                     Ada.Directories.Rename
                       (Old_Name,
                        Generation_File_Named
                          (L, Member,
                           (if Highest < 100 then 100 else Highest) + 1));
                  end if;
               end;
            end loop;
         end;
      end loop;
      L.Positional_Generations := False;
      L.Dirty := True;
   end Convert_Generation_Names;

   --  Make the current copy a generation, and roll off what falls past the
   --  number the library's definition keeps. Called with the current copy
   --  still on disk, before the new one is written.
   --
   --  ONE RENAME (Shmuel, 28 December 2026: "refactor so library copy is not
   --  necessary"). The current copy is not copied anywhere: it is renamed to
   --  the next generation number, which no file holds and none ever held. So
   --  there is no chain of renames to be interrupted, nothing to stage and
   --  no library to copy -- a failure can only be the one rename failing,
   --  and then nothing has moved at all.
   procedure Push_Generation (L : in out Handle; Name : String) is
      Keep   : constant Natural := Generations_Kept (L);
      Member : constant String := Canonical_Name (L, Name);
      Current : constant String := Member_File_Path (L, Member);
      Count, Lowest, Highest : Natural;
   begin
      if Keep <= 1 then
         --  The definition keeps only the current copy. The write that
         --  follows puts a temporary in place by rename, so the old copy
         --  goes at the moment the new one arrives and the member is never
         --  missing in between.
         return;
      end if;
      Convert_Generation_Names (L);
      if not Ada.Directories.Exists (Current) then
         return;
      end if;
      Scan_Generations (L, Member, Count, Lowest, Highest);
      Ada.Directories.Rename
        (Current, Generation_File_Named (L, Member, Highest + 1));

      --  Then the roll-off, oldest first. It comes after the rename because
      --  it is the part that can be done again: a generation that should
      --  have gone is a file too many, which the next push removes, while a
      --  generation lost early cannot be got back.
      loop
         Scan_Generations (L, Member, Count, Lowest, Highest);
         exit when Count <= Keep - 1 or else Count = 0;
         Ada.Directories.Delete_File
           (Generation_Path_Of (L, Member, Lowest));
      end loop;
   end Push_Generation;

   --  Delete every generation of a member: its history goes with it.
   --  Every file of the member's, whatever its number and whichever naming
   --  it was made under: a member's history goes with the member, and a
   --  generation left behind would be charged to the library for ever.
   procedure Drop_Generations (L : Handle; Name : String) is
      Member : constant String := Canonical_Name (L, Name);
      Count, Lowest, Highest : Natural;
   begin
      loop
         Scan_Generations (L, Member, Count, Lowest, Highest);
         exit when Count = 0;
         Ada.Directories.Delete_File
           (Generation_Path_Of (L, Member, Lowest));
      end loop;
   end Drop_Generations;

   --  TWO RENAMES, AND NOTHING COPIED (Shmuel, 28 December 2026: "refactor
   --  so library copy is not necessary"). What is current takes the next
   --  generation number, and the wanted generation takes the member's name.
   --  Nothing is read, nothing is written, and the library occupies exactly
   --  what it did: the same two files under two other names. If the second
   --  rename fails, the first is undone and the library is as it was, so
   --  there is nothing to stage and no copy of the library to make.
   --
   --  Note what this does NOT do, and did until today: it does not leave the
   --  recovered content in two places. The generation becomes the current
   --  copy instead of being copied into it, so a library that keeps three
   --  generations holds three distinct copies and not two with a twin.
   procedure Recover_Generation
     (L : in out Handle; Name : String; Back : Positive)
   is
      Member   : constant String := Canonical_Name (L, Name);
      Current  : constant String := Member_File_Path (L, Member);
      At_Index : constant Natural := Find (L, Name);
      Count, Lowest, Highest : Natural;
   begin
      if At_Index = 0 then
         Not_There (L, Name);
      end if;
      if Back > Generation_Count (L, Name) then
         No_Generation (L, Name, Back);
      end if;
      Convert_Generation_Names (L);

      declare
         --  Read after the conversion, which renames the very file wanted.
         Wanted : constant String := Generation_File (L, Member, Back);
         Length : constant Natural :=
           Natural (Ada.Directories.Size (Wanted));
         Pushed : Natural;
      begin
         Scan_Generations (L, Member, Count, Lowest, Highest);
         Pushed := Highest + 1;
         if Ada.Directories.Exists (Current) then
            Ada.Directories.Rename
              (Current, Generation_File_Named (L, Member, Pushed));
         end if;
         begin
            Ada.Directories.Rename (Wanted, Current);
         exception
            when others =>
               --  Put the current copy back before letting the failure out.
               if Ada.Directories.Exists
                    (Generation_File_Named (L, Member, Pushed))
               then
                  Ada.Directories.Rename
                    (Generation_File_Named (L, Member, Pushed), Current);
               end if;
               raise;
         end;

         --  The length is the recovered copy's; everything else about the
         --  member -- its version, who changed it, its line counts -- is the
         --  member's own and is not rolled back, which is what ISPF does.
         L.Entries (At_Index).Attr.Octet_Length := Length;
         L.Entries (At_Index).On_Disk := True;
         L.Dirty := True;

         --  Roll off anything past the number kept, oldest first, as a push
         --  does: the recovery added one generation and took one away, so
         --  there is usually nothing to do here.
         loop
            Scan_Generations (L, Member, Count, Lowest, Highest);
            exit when Count <= Generations_Kept (L) - 1 or else Count = 0;
            Ada.Directories.Delete_File
              (Generation_Path_Of (L, Member, Lowest));
         end loop;
      end;
   end Recover_Generation;

   overriding procedure Add_Member
     (L       : in out Handle;
      Name    : String;
      Content : String;
      A       : Members.Member_Attributes)
   is
      Attr : Members.Member_Attributes := A;
   begin
      Member_Names.Check (Name);
      if Has_Member (L, Name) then
         Diagnostics.Fail
           (Already_Exists'Identity,
            "the library " & L.Path & " already holds a member " &
            Canonical_Name (L, Name) & "; replacing it is Replace_Member");
      end if;

      --  Both checks before anything is written: a refusal leaves the
      --  library as it was.
      Attr.Octet_Length := Content'Length;
      Check_Directory_Space (L, Attr, Name);
      Check_Data_Space (L, Clusters_For (L, Content'Length), Name);

      Write_Member_File (Member_File_Path (L, Name), Content);
      Add (L, Name, Attr, In_Entry => True, On_Disk => True);
      L.Dirty := True;
   end Add_Member;

   overriding procedure Replace_Member
     (L       : in out Handle;
      Name    : String;
      Content : String;
      A       : Members.Member_Attributes)
   is
      At_Index : constant Natural := Find (L, Name);
      Attr     : Members.Member_Attributes := A;
      Freed    : Natural;
   begin
      if At_Index = 0 then
         Not_There (L, Name);
      end if;

      --  The old copy's space goes first, because that is what the real
      --  thing does: the new copy is written elsewhere in the allocation
      --  and the old clusters are left behind.
      Freed := Clusters_For (L, L.Entries (At_Index).Attr.Octet_Length);
      Attr.Octet_Length := Content'Length;

      declare
         Would_Free : constant Natural :=
           (if L.Policy = Reuse_At_Once then Freed else 0);
         Needed     : constant Natural := Clusters_For (L, Content'Length);
      begin
         --  Under Reuse_At_Once the old space is available to the new copy; under
         --  Emulate_Compress it is not, and that is the whole difference.
         if Space_Modelled (L)
           and then Needed > Free_Clusters (L) + Would_Free
         then
            Check_Data_Space (L, Needed, Name);   --  raises, with the count
         end if;
      end;

      --  The copy that is current becomes generation 1 before the new one
      --  is written, since afterwards there is nothing to keep.
      Push_Generation (L, Name);

      Write_Member_File (Member_File_Path (L, Name), Content);
      if L.Policy = Emulate_Compress then
         L.Waste := L.Waste + Freed;
      end if;
      L.Entries (At_Index).Attr := Attr;
      L.Entries (At_Index).In_Entry := True;
      L.Entries (At_Index).On_Disk := True;
      L.Dirty := True;
   end Replace_Member;

   overriding procedure Delete_Member (L : in out Handle; Name : String) is
      At_Index : constant Natural := Find (L, Name);
   begin
      if At_Index = 0 then
         Not_There (L, Name);
      end if;

      declare
         Path  : constant String := Member_File_Path (L, Name);
         Freed : constant Natural :=
           Clusters_For (L, L.Entries (At_Index).Attr.Octet_Length);
      begin
         Drop_Generations (L, Name);
         if Ada.Directories.Exists (Path) then
            Ada.Directories.Delete_File (Path);
         end if;
         if L.Policy = Emulate_Compress then
            L.Waste := L.Waste + Freed;
         end if;
      end;

      --  The entry goes: the order is kept, since a directory is in order.
      for I in At_Index .. L.Used - 1 loop
         L.Entries (I) := L.Entries (I + 1);
      end loop;
      L.Used := L.Used - 1;
      L.Dirty := True;
   end Delete_Member;

   function Compress (L : in out Handle) return Natural is
      Reclaimed : constant Natural := Wasted_Clusters (L);
   begin
      if Reclaimed /= 0 then
         L.Waste := 0;
         L.Dirty := True;
      end if;
      return Reclaimed;
   end Compress;

   overriding procedure Save (L : in out Handle) is
      use Ada.Text_IO;
      Final : constant String :=
        Ada.Directories.Compose (L.Path, Directory_Entry_Name);
      Temp  : constant String := Final & ".new";
      File  : File_Type;

      function Time_Image (T : Ada.Calendar.Time; Present : Boolean)
         return String is
        (if Present then Ada.Calendar.Formatting.Image (T) else Absent);

      function Format_Letter (F : Record_Format) return String is
        (case F is
            when Fixed       => "F",
            when Variable    => "V",
            when Undefined   => "U",
            when Unspecified => Absent);
   begin
      Create (File, Out_File, Temp);
      --  The header carries the library's own properties. A reader of an
      --  older header, which has the version alone, gets 0 for both, which
      --  is "not recorded" and not a value.
      --  Level 3: generations numbered by when they were made. Nothing else
      --  in the file changed, so a reader of level 2 reads everything here
      --  but the generation names, and a level-2 library is converted at its
      --  first write rather than on sight.
      Put_Line (File, Directory_Entry_Name & " 3" &
                (if L.Default_Len /= 0
                 then " lrecl=" & Image (L.Default_Len) else "") &
                (if L.Max_Gens /= 0
                 then " maxgens=" & Image (L.Max_Gens) else "") &

                (if L.Cluster_Size /= 0
                 then " cluster=" & Image (L.Cluster_Size) else "") &
                (if L.Allocation /= 0
                 then " allocated=" & Image (L.Allocation) else "") &
                (if L.Dir_Blocks /= 0
                 then " dirblocks=" & Image (L.Dir_Blocks) else "") &
                (if L.Waste /= 0 then " wasted=" & Image (L.Waste) else "") &
                (if L.Policy = Emulate_Compress
                 then " reuse=compress" else ""));
      Put_Line (File,
        "# member|version|modification|created|changed|initial|current|" &
        "modified|userid|recfm|lrecl|codepage|codepage-origin|numbering");
      Put_Line (File, "# A field of """ & Absent &
        """ is not known, which is not the same as zero.");
      for I in 1 .. L.Used loop
         declare
            M : Member_Record renames L.Entries (I);
            A : Member_Attributes renames M.Attr;
         begin
            if M.In_Entry then
               Put_Line
                 (File,
                  M.Name.all & Separator &
                  Image (A.Stats.Version) & Separator &
                  Image (A.Stats.Modification) & Separator &
                  Time_Image (A.Stats.Created, A.Stats.Has_Created) &
                  Separator &
                  Time_Image (A.Stats.Changed, A.Stats.Has_Changed) &
                  Separator &
                  Image (A.Stats.Initial_Lines) & Separator &
                  Image (A.Stats.Current_Lines) & Separator &
                  Image (A.Stats.Modified_Lines) & Separator &
                  (if A.Stats.Userid_Length = 0 then Absent
                   else A.Stats.Userid (1 .. A.Stats.Userid_Length)) &
                  Separator &
                  Format_Letter (A.Format) & Separator &
                  (if A.Length = 0 then Absent else Image (A.Length)) &
                  Separator &
                  (if A.Page_Length = 0 then Absent
                   else A.Page (1 .. A.Page_Length)) & Separator &
                  (case A.Page_Origin is
                      when Default_Applied => "default",
                      when Recorded        => "recorded",
                      --  Written out as recorded: once the library has
                      --  written it down, the entry file is where it lives.
                      when From_Attribute  => "recorded",
                      when Unset           => Absent) & Separator &
                  Numbering.Image (A.Numbers));
            end if;
         end;
      end loop;
      Close (File);

      --  Rename over the old one, so that no reader ever sees half a
      --  directory (framework.md 4.1).
      if Ada.Directories.Exists (Final) then
         Ada.Directories.Delete_File (Final);
      end if;
      Ada.Directories.Rename (Temp, Final);
      L.Dirty := False;
   exception
      when others =>
         if Is_Open (File) then
            Close (File);
         end if;
         raise;
   end Save;

end Libraries.PDS;
