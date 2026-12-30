--  pdsutil -- the command that exercises the Libraries package, and the
--  way the ooRexx tests reach it.
--
--    pdsutil --list <library>
--    pdsutil --show <library> <member>     (a member of a concatenation)
--    pdsutil --show <stream>               (a stream: its own datum)
--    pdsutil --lines <stream> [--seq[=f:l[:field-end]] | --wylbur]
--    pdsutil --lines <library> <member> [--seq[=f:l] | --wylbur]
--    pdsutil --set  <library> <member> <field>=<value> ...
--    pdsutil --concat <library> <library> ...
--
--  Fields for --set: version, modification, created, changed, initial,
--  current, modified, userid, recfm, lrecl, codepage, codepage-origin,
--  numbering (none, std, cob, stdcob, wylbur).
--  A value of "." sets the field back to not known.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Ada.Command_Line;
with Ada.Streams.Stream_IO;
with Ada.Text_IO;
with Ada.Exceptions;
with Diagnostics;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;
with Ada.Characters.Handling;
with Ada.Calendar.Formatting;
with Ada.Directories;
with Libraries;
with Libraries.PDS;
with Libraries.Tar;
with Concatenations;
with Sources;
with Sources.Member;
with Sources.Unsequenced;
with Sources.Sequenced;
with Sources.Wylbur;
with Sources.Opening;
with Numbering;
with Code_Pages;
with Record_IO;
with Members;

procedure Pdsutil is

   use Ada.Text_IO;
   use type Members.Count;
   use type Members.Code_Page_Origin;
   use type Ada.Directories.File_Kind;
   use type Libraries.Library_Access;

   Absent : constant String := ".";

   --  Is this path a stream rather than a library? A stream is an ordinary
   --  file that is not one of the packed library formats.
   --  A stream is anything whose octets can be read in sequence and that is
   --  not a library: an ordinary file, and also a device or a pipe.
   --
   --  Special_File is in that list because the two platforms disagree about
   --  what the null device is. Ada.Directories.Kind calls Windows's NUL an
   --  Ordinary_File and Linux's /dev/null a Special_File, so with
   --  Ordinary_File alone "pdsutil --lines NUL" read an empty stream while
   --  "pdsutil --lines /dev/null" was refused with "is not a library" -- the
   --  same request answered two ways, which framework.md 9, "Ports", rule 3
   --  does not allow: same behavior, or a documented difference. A character
   --  device, a pipe and /dev/stdin are all streams by the definition above,
   --  and reading one that turns out not to be readable fails where it is
   --  read, with the error the system gives (Shmuel, 28 December 2026: "For
   --  text file, special case nul, stream, tmp?" -- no special case; the
   --  classification was simply too narrow).
   function Is_Stream (Path : String) return Boolean is
      use Ada.Directories;
   begin
      return Exists (Path)
        and then Kind (Path) in Ordinary_File | Special_File
        and then not (Path'Length > 4
                      and then Ada.Characters.Handling.To_Lower
                                 (Path (Path'Last - 3 .. Path'Last)) = ".tar");
   end Is_Stream;

   --  Open the library the path names: a directory is a PDS, a name ending
   --  in .tar is a tar. Further formats -- zip, gz, iebcopy -- are further
   --  subclasses of Libraries and come in here, nowhere else.
   function Open_Library (Path : String) return Libraries.Library_Access is
      use Ada.Directories;
   begin
      if Exists (Path) and then Kind (Path) = Directory then
         return new Libraries.PDS.Handle'(Libraries.PDS.Open (Path));
      elsif Path'Length > 4
        and then Ada.Characters.Handling.To_Lower
                   (Path (Path'Last - 3 .. Path'Last)) = ".tar"
      then
         return new Libraries.Tar.Handle'(Libraries.Tar.Open (Path));
      else
         Diagnostics.Fail
           (Libraries.Not_A_Library'Identity,
            Path & " is not a library: a library is either a directory"
            & " whose files are the members (pds) or one file holding the"
            & " members inside it (tar, and in time zip, gz, iebcopy)");
         return null;
      end if;
   end Open_Library;

   --  WHAT A FAILED COMMAND LEAVES BEHIND: nothing (framework.md 8, rule 0d,
   --  and pds/REQUIREMENTS.md). A command that writes many members must not
   --  stop in the middle and leave half a library, so the new state is built
   --  in a directory beside the target and put in place only when all of it
   --  has been written. Two commands build there: --copy, which writes many
   --  members, and --recover, which moves a member's generations along a
   --  chain of renames that must not be left half walked.
   --
   --  The names are derived from the target and are refused if they exist, so
   --  that two copies into one library cannot collide and nothing of
   --  somebody's is overwritten by a staging name.
   function Staging_Path (Target : String) return String is
     (Target & ".staging");

   --  Remove a tree if it is there. Used to clean up after a failure, where
   --  raising again out of the cleanup would hide the real diagnostic.
   procedure Discard (Path : String) is
   begin
      if Ada.Directories.Exists (Path) then
         Ada.Directories.Delete_Tree (Path);
      end if;
   exception
      when others => null;
   end Discard;


   --  Put the staged library in place: one rename, because only a target
   --  that is not there yet is staged. Nothing copies a library (Shmuel, 28
   --  December 2026: "refactor so library copy is not necessary"), so there
   --  is no case here where an existing library has to be moved aside -- a
   --  command that writes into one writes into it.
   procedure Put_In_Place (Stage : String; Target : String) is
      use Ada.Directories;
   begin
      if Exists (Target) then
         raise Constraint_Error
           with Target & " appeared while it was being built: the copy is in "
                & Stage & ", and nothing of it has been put in place";
      end if;
      Rename (Stage, Target);
   end Put_In_Place;

   --  A DIAGNOSTIC NAMES THE LIBRARY THE USER NAMED. The staging library is
   --  this program's business, not the user's: a refusal that said "member
   --  ALPHA of L.staging" would answer a question nobody asked (framework.md
   --  8, rule 0d). The failure is raised again with its own identity and its
   --  own words, the staging name replaced by the target throughout.
   procedure Re_Raise_About
     (E : Ada.Exceptions.Exception_Occurrence;
      Stage : String; Target : String)
   is
      Text : constant String := Diagnostics.Text_Of (E);
      Said : String renames Text;
      Out_Text : String (1 .. Said'Length + 64 * Target'Length);
      Last : Natural := 0;
      I    : Positive := Said'First;
   begin
      while I <= Said'Last loop
         if I + Stage'Length - 1 <= Said'Last
           and then Said (I .. I + Stage'Length - 1) = Stage
         then
            Out_Text (Last + 1 .. Last + Target'Length) := Target;
            Last := Last + Target'Length;
            I := I + Stage'Length;
         else
            Last := Last + 1;
            Out_Text (Last) := Said (I);
            I := I + 1;
         end if;
      end loop;
      Ada.Exceptions.Raise_Exception
        (Ada.Exceptions.Exception_Identity (E), Out_Text (1 .. Last));
   end Re_Raise_About;

   --  One field=value of a library's own definition, applied to an open
   --  library. Shared by --create and --set-library so that the two cannot
   --  come to accept different fields (framework.md 8, "Code reuse").
   --  Raises Constraint_Error, with the pair in the message, for a pair that
   --  is not field=value, a field a library does not carry, or a value a
   --  field does not take.
   procedure Set_Library_Field
     (L    : in out Libraries.PDS.Handle;
      Pair : String)
   is
      At_Eq : constant Natural := Ada.Strings.Fixed.Index (Pair, "=");
   begin
      if At_Eq = 0 then
         raise Constraint_Error with "expected field=value, not " & Pair;
      end if;
      declare
         Field : constant String := Pair (Pair'First .. At_Eq - 1);
         Value : constant String := Pair (At_Eq + 1 .. Pair'Last);
      begin
         if Field = "lrecl" then
            Libraries.PDS.Set_Default_Length (L, Natural'Value (Value));
         elsif Field = "maxgens" then
            Libraries.PDS.Set_Maximum_Generations (L, Natural'Value (Value));
         elsif Field = "sectorsize" then
            raise Constraint_Error
              with "the sector size is the volume's, not the library's: it" &
                   " is read from the file system, which here reports" &
                   Natural'Image (Libraries.PDS.Sector_Octets (L)) &
                   " octets to the sector and" &
                   Natural'Image (Libraries.PDS.Cluster_Octets (L)) &
                   " to the cluster";
         elsif Field = "allocated" then
            Libraries.PDS.Set_Allocated_Clusters (L, Natural'Value (Value));
         elsif Field = "dirblocks" then
            Libraries.PDS.Set_Directory_Blocks (L, Natural'Value (Value));
         elsif Field = "reuse" then
            if Value = "compress" then
               Libraries.PDS.Set_Reuse (L, Libraries.PDS.Emulate_Compress);
            elsif Value = "atonce" then
               Libraries.PDS.Set_Reuse (L, Libraries.PDS.Reuse_At_Once);
            else
               raise Constraint_Error
                 with "reuse is compress or atonce, not " & Value;
            end if;
         else
            raise Constraint_Error
              with "a library carries lrecl, maxgens, allocated, dirblocks" &
                   " and reuse, not " & Field;
         end if;
      end;
   end Set_Library_Field;

   --  Every line, with its number where the source carries one, in the form
   --  THAT source's numbering uses: whole digits for ISPF and the other
   --  schemes that keep the number in columns of the record, iiii.fff for
   --  WYLBUR, whose numbers are fractional (Shmuel, 30 December 2026: "x,y
   --  is Wylbur; IPF uses integers"). The source is asked, because the
   --  number cannot say: one type holds both, in thousandths.
   --  Levels shows each line's modification level beside its number, for a
   --  caller that named a field with one (--seq=73:78:80). It is off
   --  otherwise, so that naming a field of digits alone lists what it always
   --  listed.
   procedure List_Lines (Datum  : Sources.Source'Class;
                         Levels : Boolean := False) is
   begin
      for I in 1 .. Datum.Line_Count loop
         if not Datum.Has_Sequence_Numbers then
            Put_Line (Datum.Line_Text (I));
         else
            --  A line with no number of its own shows as dots in the same
            --  column: the facility renders that, so this command no longer
            --  decides it and the next caller of it cannot decide otherwise.
            Put_Line (Sources.Shown (Datum, I) & " " &
                      (if Levels
                       then Sources.Image (Datum.Modification_Level_Of (I)) &
                            " "
                       else "") &
                      Datum.Line_Text (I));
         end if;
      end loop;
   end List_Lines;

   --  A file's octets, as they are, for a member being added or replaced.
   function Whole_File (Path : String) return String is
      use type Ada.Streams.Stream_Element_Offset;
      File : Ada.Streams.Stream_IO.File_Type;
   begin
      Ada.Streams.Stream_IO.Open
        (File, Ada.Streams.Stream_IO.In_File, Path);
      declare
         Length : constant Ada.Streams.Stream_Element_Offset :=
           Ada.Streams.Stream_Element_Offset
             (Ada.Streams.Stream_IO.Size (File));
         Image  : Ada.Streams.Stream_Element_Array (1 .. Length);
         Last   : Ada.Streams.Stream_Element_Offset;
         Text   : String (1 .. Natural (Length));
      begin
         Ada.Streams.Stream_IO.Read (File, Image, Last);
         Ada.Streams.Stream_IO.Close (File);
         for I in 1 .. Natural (Last) loop
            Text (I) := Character'Val
              (Image (Ada.Streams.Stream_Element_Offset (I)));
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

   --  Where the code page tables are: the service takes the directory from
   --  its caller rather than knowing one.
   function Table_Directory return String is
     (if Ada.Directories.Exists ("codepage/tables") then "codepage/tables"
      elsif Ada.Directories.Exists ("../codepage/tables")
      then "../codepage/tables"
      else "../../codepage/tables");

   --  A record shown as octets, for want of a recorded code page.
   function Hex_Of (Data : Record_IO.Octets) return String is
      Digits_16 : constant String := "0123456789ABCDEF";
      Text      : String (1 .. Data'Length * 2);
      At_Char   : Natural := 0;
   begin
      for B of Data loop
         At_Char := At_Char + 1;
         Text (At_Char) := Digits_16 (Digits_16'First + Natural (B) / 16);
         At_Char := At_Char + 1;
         Text (At_Char) := Digits_16 (Digits_16'First + Natural (B) mod 16);
      end loop;
      return Text;
   end Hex_Of;

   use type Code_Pages.Page_Access;

   procedure Usage is
   begin
      Put_Line (Standard_Error, "usage:");
      Put_Line (Standard_Error, "  pdsutil --list <library>");
      Put_Line (Standard_Error,
                "  pdsutil --create <library> [lrecl=<n>] [maxgens=<n>]" &
                " [allocated=<clusters>] [dirblocks=<n>]" &
                " [reuse=compress|atonce]");
      Put_Line (Standard_Error,
                "  pdsutil --copy <library> <library>");
      Put_Line (Standard_Error,
                "  pdsutil --show <library> <member>   or   --show <stream>");
      Put_Line (Standard_Error,
                "  pdsutil --set  <library> <member> <field>=<value> ...");
      Put_Line (Standard_Error,
                "  pdsutil --set-library <library> lrecl=<n> maxgens=<n>" &
                " allocated=<clusters> dirblocks=<n>" &
                " reuse=compress|atonce");
      Put_Line (Standard_Error,
                "  pdsutil --space <library>");
      Put_Line (Standard_Error,
                "  pdsutil --format <library>");
      Put_Line (Standard_Error,
                "  pdsutil --add|--replace <library> <member> <file>");
      Put_Line (Standard_Error,
                "  pdsutil --delete <library> <member>");
      Put_Line (Standard_Error,
                "  pdsutil --compress <library>");
      Put_Line (Standard_Error,
                "  pdsutil --records <library> <member>");
      Put_Line (Standard_Error,
                "  pdsutil --generations <library> <member>");
      Put_Line (Standard_Error,
                "  pdsutil --generation <library> <member> <n>");
      Put_Line (Standard_Error,
                "  pdsutil --recover <library> <member> <n>");
      Put_Line (Standard_Error,
                "  pdsutil --concat <library> <library> ...");
      Put_Line (Standard_Error,
                "  pdsutil --lines <stream>" &
                " [--seq=first:last[:field-end] | --wylbur]");
      Put_Line (Standard_Error,
                "    a third column ends a field whose last two columns are" &
                " the line's modification level, as a standard field in a" &
                " member with statistics has: --seq=73:78:80 is six digits" &
                " of number and two of level, and the level is listed" &
                " beside the number");
      Put_Line (Standard_Error,
                "  pdsutil --lines <library> <member> [--seq | --wylbur]");
      Put_Line (Standard_Error,
                "A source is a directory, a .tar archive, or a plain file.");
      Ada.Command_Line.Set_Exit_Status (2);
   end Usage;

   function Image (C : Members.Count) return String is
     (if C = Members.Unknown_Count then "unknown"
      else Ada.Strings.Fixed.Trim
             (Members.Count'Image (C), Ada.Strings.Both));

   procedure Show (Datum : Sources.Source'Class) is
      A : constant Members.Member_Attributes := Datum.Attributes;
   begin
      --  The kind of library a member was found in, or the kind of stream:
      --  "kind" answers what was read, as it always did.
      Put_Line ("kind            " &
                (if Datum in Sources.Member.Handle'Class
                 then Sources.Member.Held_By
                        (Sources.Member.Handle (Datum)).Kind
                 else Datum.Kind));
      Put_Line ("source-kind     " & Datum.Kind);
      Put_Line ("cannot-hold     " &
                (if Datum.Cannot_Represent = "" then "nothing"
                 else Datum.Cannot_Represent));
      Put_Line ("lines           " &
                Ada.Strings.Fixed.Trim
                  (Natural'Image (Datum.Line_Count), Ada.Strings.Both));
      Put_Line ("numbered        " &
                (if Datum.Has_Sequence_Numbers then "yes" else "no"));
      Put_Line ("numbering       " & Numbering.Image (A.Numbers));
      if Numbering.In_The_Record (A.Numbers) then
         declare
            Where : Numbering.Field;
         begin
            Where := Numbering.Field_Of (A.Numbers, A.Format, A.Length);
            Put_Line ("number-field    columns" &
                      Positive'Image (Where.First) & " to" &
                      Positive'Image (Where.Last));
            if A.Numbers in Members.ISPF_Standard | Members.ISPF_Both then
               --  Where the number itself is, and where the line's
               --  modification level is: with statistics the field's last
               --  two columns are the level and not part of the number.
               declare
                  Number : constant Numbering.Field :=
                    Numbering.Number_Field (A.Format, A.Length, A.Has_Stats);
                  Level  : constant Numbering.Field :=
                    Numbering.Level_Field (A.Format, A.Length, A.Has_Stats);
               begin
                  Put_Line ("number-digits   columns" &
                            Positive'Image (Number.First) & " to" &
                            Positive'Image (Number.Last));
                  if Level.Last >= Level.First then
                     Put_Line ("level-field     columns" &
                               Positive'Image (Level.First) & " to" &
                               Positive'Image (Level.Last));
                  else
                     Put_Line ("level-field     none: the member has no" &
                               " statistics, so all eight columns are the" &
                               " number");
                  end if;
               end;
            end if;
         exception
            when Numbering.Unknown_Placement =>
               --  Said to be numbered, but the record format that decides
               --  where the field is was never recorded: say so rather than
               --  guess.
               Put_Line ("number-field    not known: " &
                         Numbering.Image (A.Numbers) &
                         " numbering needs the record format");
         end;
      end if;
      if Datum in Sources.Member.Handle'Class then
         Put_Line ("part            " &
                   Ada.Strings.Fixed.Trim
                     (Positive'Image (Sources.Member.Part_Number
                                        (Sources.Member.Handle (Datum))),
                      Ada.Strings.Both));
      end if;
      --  The spelling the container keeps, not the one typed on the command
      --  line: a caseless match must not hide which case is recorded.
      Put_Line ("member          " & Datum.Name);
      Put_Line ("statistics      " & (if A.Has_Stats then "yes" else "none"));
      Put_Line ("version         " & Image (A.Stats.Version));
      Put_Line ("modification    " & Image (A.Stats.Modification));
      Put_Line ("created         " &
                (if A.Stats.Has_Created
                 then Ada.Calendar.Formatting.Image (A.Stats.Created)
                 else "unknown"));
      Put_Line ("changed         " &
                (if A.Stats.Has_Changed
                 then Ada.Calendar.Formatting.Image (A.Stats.Changed)
                 else "unknown"));
      Put_Line ("initial         " & Image (A.Stats.Initial_Lines));
      Put_Line ("current         " & Image (A.Stats.Current_Lines));
      Put_Line ("modified        " & Image (A.Stats.Modified_Lines));
      Put_Line ("userid          " &
                (if A.Stats.Userid_Length = 0 then "unknown"
                 else A.Stats.Userid (1 .. A.Stats.Userid_Length)));
      Put_Line ("recfm           " &
                (case A.Format is
                    when Members.Fixed       => "F",
                    when Members.Variable    => "V",
                    when Members.Undefined   => "U",
                    when Members.Unspecified => "unspecified"));
      Put_Line ("lrecl           " &
                (if A.Length = 0 then "unspecified"
                 else Ada.Strings.Fixed.Trim
                        (Natural'Image (A.Length), Ada.Strings.Both)));
      Put_Line ("codepage        " &
                (if A.Page_Length = 0 then "unset"
                 else A.Page (1 .. A.Page_Length)));
      Put_Line ("codepage-origin " &
                (case A.Page_Origin is
                    when Members.Unset           => "unset",
                    when Members.Recorded        => "recorded",
                    when Members.From_Attribute  => "attribute",
                    when Members.Default_Applied => "default"));
      Put_Line ("codepage-conflict " &
                (if A.Page_Disagrees then "yes" else "no"));
      Put_Line ("attribute-page  " &
                (if A.Attribute_Length = 0 then "none"
                 else A.Attribute_Page (1 .. A.Attribute_Length)));
      Put_Line ("octets           " &
                (if A.Octet_Length = 0 then "unknown"
                 else Ada.Strings.Fixed.Trim
                        (Natural'Image (A.Octet_Length), Ada.Strings.Both)));
      if Datum in Sources.Member.Handle'Class
        and then Sources.Member.Held_By
                   (Sources.Member.Handle (Datum)).all in
                 Libraries.PDS.Handle'Class
      then
         Put_Line ("path            " &
                   Libraries.PDS.Member_Path
                     (Libraries.PDS.Handle
                        (Sources.Member.Held_By
                           (Sources.Member.Handle (Datum)).all),
                      Datum.Name));
      end if;
   end Show;

   procedure Apply
     (A : in out Members.Member_Attributes; Field, Value : String)
   is
      Clearing : constant Boolean := Value = Absent;

      function As_Count return Members.Count is
        (if Clearing then Members.Unknown_Count
         else Members.Count'Value (Value));
   begin
      if Field = "version" then
         A.Stats.Version := As_Count;
      elsif Field = "modification" then
         A.Stats.Modification := As_Count;
      elsif Field = "initial" then
         A.Stats.Initial_Lines := As_Count;
      elsif Field = "current" then
         A.Stats.Current_Lines := As_Count;
      elsif Field = "modified" then
         A.Stats.Modified_Lines := As_Count;
      elsif Field = "created" then
         A.Stats.Has_Created := not Clearing;
         if not Clearing then
            A.Stats.Created := Ada.Calendar.Formatting.Value (Value);
         end if;
      elsif Field = "changed" then
         A.Stats.Has_Changed := not Clearing;
         if not Clearing then
            A.Stats.Changed := Ada.Calendar.Formatting.Value (Value);
         end if;
      elsif Field = "userid" then
         if Clearing then
            A.Stats.Userid_Length := 0;
         else
            A.Stats.Userid (1 .. Value'Length) := Value;
            A.Stats.Userid_Length := Value'Length;
         end if;
      elsif Field = "recfm" then
         A.Format := (if Clearing then Members.Unspecified
                      elsif Value = "F" then Members.Fixed
                      elsif Value = "V" then Members.Variable
                      elsif Value = "U" then Members.Undefined
                      else raise Constraint_Error
                             with "recfm must be F, V or U, not " & Value);
      elsif Field = "lrecl" then
         A.Length := (if Clearing then 0 else Natural'Value (Value));
      elsif Field = "codepage" then
         if Clearing then
            A.Page_Length := 0;
            A.Page_Origin := Members.Unset;
         else
            A.Page (1 .. Value'Length) := Value;
            A.Page_Length := Value'Length;
            if A.Page_Origin = Members.Unset then
               A.Page_Origin := Members.Recorded;
            end if;
         end if;
      elsif Field = "numbering" then
         A.Numbers := Numbering.Value (Value);

      elsif Field = "codepage-origin" then
         A.Page_Origin := (if Value = "default" then Members.Default_Applied
                           elsif Value = "recorded" then Members.Recorded
                           elsif Clearing then Members.Unset
                           else raise Constraint_Error
                                  with "codepage-origin must be recorded, "
                                       & "default or ., not " & Value);
      else
         raise Constraint_Error with "there is no field named " & Field;
      end if;

      A.Has_Stats := A.Stats.Version /= Members.Unknown_Count
                     or else A.Stats.Has_Changed
                     or else A.Stats.Current_Lines /= Members.Unknown_Count;
   end Apply;

begin
   if Ada.Command_Line.Argument_Count < 2 then
      Usage;
      return;
   end if;

   declare
      Command : constant String := Ada.Command_Line.Argument (1);
      Path    : constant String := Ada.Command_Line.Argument (2);
   begin
      if Command = "--list" then
         declare
            C : constant Libraries.Library_Access := Open_Library (Path);
         begin
            --  What the library itself carries comes first: it is the
            --  context for every length below it (pds/REQUIREMENTS.md).
            if Ada.Directories.Exists (Path)
              and then Ada.Directories.Kind (Path) = Ada.Directories.Directory
            then
               declare
                  L : constant Libraries.PDS.Handle :=
                    Libraries.PDS.Open (Path);
               begin
                  Put_Line
                    ("library-lrecl " &
                     (if Libraries.PDS.Default_Length (L) = 0 then "unset"
                      else Ada.Strings.Fixed.Trim
                             (Natural'Image (Libraries.PDS.Default_Length (L)),
                              Ada.Strings.Both)));
                  Put_Line
                    ("library-maxgens " &
                     (if Libraries.PDS.Maximum_Generations (L) = 0
                      then "unset: the current copy only"
                      else Ada.Strings.Fixed.Trim
                             (Natural'Image
                                (Libraries.PDS.Maximum_Generations (L)),
                              Ada.Strings.Both)));
               end;
            end if;

            --  One line a member: the name, then what the member list of the
            --  original shows -- version and modification, when it was last
            --  changed, how many lines it has now, and who changed it --
            --  where the library has statistics, and "no-stats" where it has
            --  none, which a format that cannot keep them answers for every
            --  member (pds/FORMATS.md).
            for I in 1 .. C.Member_Count loop
               declare
                  Name : constant String := C.Member_Name (I);
                  A    : constant Members.Member_Attributes :=
                    C.Attributes (Name);
                  function Level return String is
                    (if A.Stats.Version = Members.Unknown_Count
                       and then A.Stats.Modification = Members.Unknown_Count
                     then "" else Image (A.Stats.Version) & "." &
                                  Image (A.Stats.Modification));
                  function Changed return String is
                    (if A.Stats.Has_Changed
                     then Ada.Calendar.Formatting.Image (A.Stats.Changed)
                     else "");
                  function Who return String is
                    (if A.Stats.Userid_Length = 0 then ""
                     else A.Stats.Userid (1 .. A.Stats.Userid_Length));
                  function Lines return String is
                    (if A.Stats.Current_Lines = Members.Unknown_Count then ""
                     else Image (A.Stats.Current_Lines) & " lines");
                  function Joined (Parts : String) return String is
                    (if Parts = "" then "stats" else Parts);
               begin
                  if not A.Has_Stats then
                     Put_Line (Name & " no-stats");
                  else
                     Put_Line
                       (Name & " " &
                        Joined (Ada.Strings.Fixed.Trim
                          (Level & (if Level = "" then "" else " ") &
                           Changed & (if Changed = "" then "" else " ") &
                           Lines & (if Lines = "" then "" else " ") & Who,
                           Ada.Strings.Both)));
                  end if;
               end;
            end loop;
         end;

      elsif Command = "--show" then
         --  A text file needs no member name: it is its own datum. Anything
         --  else needs one, since a container has nothing picked out.
         --  Is_Stream, not a test of its own: a device and a pipe are
         --  streams too, and this branch had its own narrower copy of the
         --  question, which made "--show /dev/null" print the usage on POSIX
         --  while "--show NUL" worked on Windows.
         if Ada.Command_Line.Argument_Count < 3
           and then not Is_Stream (Path)
         then
            Usage;
            return;
         end if;
         --  A source is a member of a concatenation, or a text file
         --  (Shmuel, 27 December 2026). A single library or archive is a
         --  concatenation of one part, as a DD naming one data set is.
         declare
            Member : constant String :=
              (if Ada.Command_Line.Argument_Count >= 3
               then Ada.Command_Line.Argument (3) else "");
         begin
            if Is_Stream (Path) then
               Show (Sources.Unsequenced.Open (Path));
            else
               --  Opened as the numbering the member records, so that what
               --  is shown is the source a reader would get
               --  (sources-opening.ads). Where that cannot be done -- a
               --  member said to be numbered whose record format was never
               --  recorded -- showing it is still the right answer: the
               --  trouble is reported, and the member is shown as a member,
               --  because a user asking what is wrong must not be refused
               --  the one thing that would tell them.
               declare
                  Lib : constant Libraries.Library_Access :=
                    Open_Library (Path);
               begin
                  Show (Sources.Opening.Open (Lib, Member).all);
               exception
                  when E : Numbering.Unknown_Placement =>
                     Put_Line (Standard_Error,
                               "cannot read it as numbered: " &
                               Diagnostics.Text_Of (E));
                     declare
                        Chain : constant Concatenations.Chain_Access :=
                          new Concatenations.Chain;
                     begin
                        Concatenations.Append (Chain.all, Lib);
                        Show (Sources.Member.Open (Chain, Member));
                     end;
               end;
            end if;
         end;

      elsif Command = "--lines" then
         if Ada.Command_Line.Argument_Count < 2 then
            Usage;
            return;
         end if;
         declare
            --  An option says which stream kind to read the file as: nothing
            --  in the octets can say whether columns 73 to 80 are a sequence
            --  number or data, so the caller says (sources-sequenced.ads).
            Second : constant String :=
              (if Ada.Command_Line.Argument_Count >= 3
               then Ada.Command_Line.Argument (3) else "");
         begin
            if Second = "--wylbur" then
               List_Lines (Sources.Wylbur.Open (Path));
            elsif Second'Length >= 5
              and then Second (Second'First .. Second'First + 4) = "--seq"
            then
               declare
                  Colon : constant Natural :=
                    Ada.Strings.Fixed.Index (Second, ":");
                  Equal : constant Natural :=
                    Ada.Strings.Fixed.Index (Second, "=");
                  --  A third part names the end of the FIELD where its last
                  --  two columns are the line's modification level, as a
                  --  statistics-bearing standard field has: --seq=73:78:80
                  --  is six digits of number and two of level.
                  Second_Colon : constant Natural :=
                    (if Colon = 0 then 0
                     else Ada.Strings.Fixed.Index
                            (Second (Colon + 1 .. Second'Last), ":"));
               begin
                  if Equal = 0 or else Colon = 0 then
                     --  No default columns: a sequence number that is not
                     --  stored cannot be worked out, and one that is stored
                     --  is somewhere the caller or the member says.
                     Put_Line (Standard_Error,
                               "--seq takes the columns, as --seq=73:80:" &
                               " there is no default field, since a" &
                               " sequence number is recorded and not" &
                               " guessed");
                     Ada.Command_Line.Set_Exit_Status (2);
                  else
                     declare
                        Number_Last : constant String :=
                          (if Second_Colon = 0
                           then Second (Colon + 1 .. Second'Last)
                           else Second (Colon + 1 .. Second_Colon - 1));
                        Field_Last  : constant Natural :=
                          (if Second_Colon = 0 then 0
                           else Natural'Value
                                  (Second (Second_Colon + 1 .. Second'Last)));
                     begin
                        List_Lines
                          (Sources.Sequenced.Open
                             (Path,
                              Sources.Sequenced.Column'Value
                                (Second (Equal + 1 .. Colon - 1)),
                              Sources.Sequenced.Column'Value (Number_Last),
                              Level_Last => Field_Last),
                           Levels => Field_Last /= 0);
                     end;
                  end if;
               end;
            elsif Is_Stream (Path) then
               List_Lines (Sources.Unsequenced.Open (Path));
            else
               --  A library and a member. The four kinds stand side by side,
               --  so a member stored in WYLBUR edit format or with a
               --  sequence field is read as that stream kind over the
               --  member's octets; with no option it is the member itself.
               declare
                  Chain : constant Concatenations.Chain_Access :=
                    new Concatenations.Chain;
                  Lib   : constant Libraries.Library_Access :=
                    Open_Library (Path);
                  Third : constant String :=
                    (if Ada.Command_Line.Argument_Count >= 4
                     then Ada.Command_Line.Argument (4) else "");
               begin
                  Concatenations.Append (Chain.all, Lib);
                  if Third = "" then
                     --  What the member itself says it carries: ISPF
                     --  standard or COBOL numbering, WYLBUR's, or none
                     --  (sources-opening.ads).
                     List_Lines (Sources.Opening.Open (Lib, Second).all);
                  elsif Third = "--cob-field" then
                     List_Lines
                       (Sources.Opening.Open_Cobol (Lib, Second).all);
                  elsif Third = "--wylbur" then
                     List_Lines
                       (Sources.Wylbur.Open_Member
                          (Lib.Canonical_Name (Second),
                           Lib.Content (Second),
                           Lib.Attributes (Second),
                           Lib.Kind));
                  elsif Third'Length >= 5
                    and then Third (Third'First .. Third'First + 4) = "--seq"
                  then
                     declare
                        Colon : constant Natural :=
                          Ada.Strings.Fixed.Index (Third, ":");
                        Equal : constant Natural :=
                          Ada.Strings.Fixed.Index (Third, "=");
                     begin
                        if Equal = 0 or else Colon = 0 then
                           Put_Line (Standard_Error,
                                     "--seq takes the columns, as" &
                                     " --seq=73:80, or leave it off to read" &
                                     " the member as the numbering its" &
                                     " entry records");
                           Ada.Command_Line.Set_Exit_Status (2);
                        else
                           List_Lines
                             (Sources.Sequenced.Open_Member
                                (Lib.Canonical_Name (Second),
                                 Lib.Content (Second),
                                 Lib.Attributes (Second),
                                 Lib.Kind,
                                 Sources.Sequenced.Column'Value
                                   (Third (Equal + 1 .. Colon - 1)),
                                 Sources.Sequenced.Column'Value
                                   (Third (Colon + 1 .. Third'Last))));
                        end if;
                     end;
                  else
                     List_Lines (Sources.Member.Open (Chain, Second));
                  end if;
                  pragma Warnings (Off, Chain);
               end;
            end if;
         end;

      elsif Command = "--concat" then
         --  Parts of any kind, in search order: a directory, a tar, a plain
         --  file, in any mixture (Shmuel, 27 December 2026).
         declare
            C : aliased Concatenations.Chain;

            --  A PART MAY ITSELF BE A CHAIN, which is how a DD built from
            --  other DDs behaves (framework.md 4.1). [ and ] in the argument
            --  list open and close such a part, so that the nesting the
            --  design allows can actually be built:
            --
            --     pdsutil --concat MYLIB [ OTHER lib.tar ] third.zip
            --
            --  The nested chains are allocated and never freed: pdsutil
            --  builds a chain, reads it and exits, and a chain does not own
            --  its parts in any case.
            Depth : Natural := 0;
            Stack : array (1 .. 8) of Concatenations.Chain_Access;

            function Current return Concatenations.Chain_Access is
              (if Depth = 0 then C'Unchecked_Access else Stack (Depth));
         begin
            for I in 2 .. Ada.Command_Line.Argument_Count loop
               declare
                  Word : constant String := Ada.Command_Line.Argument (I);
               begin
                  if Word = "[" then
                     if Depth = Stack'Last then
                        raise Constraint_Error
                          with "concatenations nested more than" &
                               Natural'Image (Stack'Last) & " deep are a" &
                               " mistake, not a use";
                     end if;
                     declare
                        Nested : constant Concatenations.Chain_Access :=
                          new Concatenations.Chain;
                        Outer  : constant Concatenations.Chain_Access :=
                          Current;
                     begin
                        Concatenations.Append (Outer.all, Nested);
                        Depth := Depth + 1;
                        Stack (Depth) := Nested;
                     end;
                  elsif Word = "]" then
                     if Depth = 0 then
                        raise Constraint_Error
                          with "a ] with no [ before it: a nested part has" &
                               " to be opened before it can be closed";
                     end if;
                     Depth := Depth - 1;
                  else
                     Concatenations.Append (Current.all, Open_Library (Word));
                  end if;
               end;
            end loop;
            if Depth /= 0 then
               raise Constraint_Error
                 with "a [ with no ] after it: the nested part was never" &
                      " closed";
            end if;
            Put_Line ("parts          " &
                      Ada.Strings.Fixed.Trim
                        (Natural'Image (Concatenations.Part_Count (C)),
                         Ada.Strings.Both));
            --  Space is per part, in octets, and never totalled: the parts
            --  may sit on different file systems, each allocating in
            --  clusters of its own size, and a tar or a zip allocates
            --  nothing of its own, so a chain-wide figure would be a number
            --  no file system would honour (Shmuel, 28 December 2026: "it's
            --  an allocation and chaining issue, not just quota").
            for P in 1 .. Concatenations.Part_Count (C) loop
               declare
                  S : constant Libraries.Space :=
                    Concatenations.Part_Space (C, P);
                  function Octets (N : Natural) return String is
                    (Ada.Strings.Fixed.Trim (Natural'Image (N),
                                             Ada.Strings.Both));
               begin
                  Put_Line ("part" & Positive'Image (P) & "          " &
                            Concatenations.Part_Kind (C, P));
                  Put_Line
                    ("part" & Positive'Image (P) & " space    " &
                     (if not S.Modelled then "not modelled"
                      else "allocated " & Octets (S.Allocated_Octets) &
                           " octets, used " & Octets (S.Used_Octets) &
                           ", wasted " & Octets (S.Wasted_Octets) &
                           ", free " & Octets (S.Free_Octets) &
                           ", allocated in units of " &
                           Octets (S.Unit_Octets) & " octets"));
               end;
            end loop;
            Put_Line ("cannot-hold    " &
                      (if Concatenations.Cannot_Represent (C) = ""
                       then "nothing"
                       else Concatenations.Cannot_Represent (C)));
            --  Where a write goes, which is the chain's own rule and the
            --  original's: the first part, as a DD opened for output writes
            --  to the first data set (framework.md 4.1). Said here because a
            --  user who has just read that a member comes from part 3 would
            --  otherwise expect to write back to part 3.
            if Concatenations.Part_Count (C) /= 0 then
               Put_Line
                 ("write-to       part" &
                  Natural'Image (Concatenations.Part_Written_To (C)) & " " &
                  Concatenations.Part_Kind (C, 1) &
                  (if not Concatenations.Writable (C)
                   then ", which cannot take a write here"
                   elsif Concatenations.Part_Count (C) = 1 then ""
                   else ", and a member written there hides any of that" &
                        " name further down"));
            end if;
            for I in 1 .. Concatenations.Member_Count (C) loop
               declare
                  Name  : constant String :=
                    Concatenations.Member_Name (C, I);
                  Won   : constant Natural :=
                    Concatenations.Part_Holding (C, Name);
                  Behind : Natural :=
                    Concatenations.Next_Part_Holding (C, Name, Won);
                  Shadowed : String (1 .. 256);
                  Last     : Natural := 0;
               begin
                  --  What the winner hides. The chain cannot reach these at
                  --  all, so a listing that named only the winner would be
                  --  the whole truth about what is readable and none of the
                  --  truth about what is there.
                  while Behind /= 0 loop
                     declare
                        Says : constant String :=
                          (if Last = 0 then ", also in part" else " and part")
                          & Natural'Image (Behind) & " " &
                          Concatenations.Part_Kind (C, Behind);
                     begin
                        exit when Last + Says'Length > Shadowed'Last;
                        Shadowed (Last + 1 .. Last + Says'Length) := Says;
                        Last := Last + Says'Length;
                     end;
                     Behind := Concatenations.Next_Part_Holding
                                 (C, Name, Behind);
                  end loop;
                  Put_Line
                    (Name & " from part" & Natural'Image (Won) & " " &
                     Concatenations.Part_Kind (C, Won) &
                     Shadowed (1 .. Last) &
                     (if Last = 0 then ""
                      else " (hidden: the first part holding a name wins)"));
               end;
            end loop;
         end;

      elsif Command = "--concat-add" or else Command = "--concat-delete" then
         --  WRITING THROUGH A CONCATENATION, which goes to the first part
         --  whatever part a read would find (framework.md 4.1). The member
         --  comes first and the parts follow, since the parts are the
         --  variable-length list:
         --
         --     pdsutil --concat-add    PARSER parser.txt MYLIB OTHER
         --     pdsutil --concat-delete PARSER            MYLIB OTHER
         declare
            Adding : constant Boolean := Command = "--concat-add";
            Least  : constant Natural := (if Adding then 5 else 4);
         begin
            if Ada.Command_Line.Argument_Count < Least then
               Usage;
               return;
            end if;
            declare
               Member : constant String := Ada.Command_Line.Argument (2);
               First  : constant Positive := (if Adding then 4 else 3);
               C      : Concatenations.Chain;
            begin
               for I in First .. Ada.Command_Line.Argument_Count loop
                  Concatenations.Append
                    (C, Open_Library (Ada.Command_Line.Argument (I)));
               end loop;
               Put_Line ("parts          " &
                         Ada.Strings.Fixed.Trim
                           (Natural'Image (Concatenations.Part_Count (C)),
                            Ada.Strings.Both));
               Put_Line ("write-to       part" &
                         Natural'Image (Concatenations.Part_Written_To (C)) &
                         " " & Concatenations.Part_Kind (C, 1));
               if Adding then
                  --  What this write is about to make unreachable, said
                  --  BEFORE it happens: the copy in a later part stays in
                  --  that library and is still readable there, but no
                  --  longer through this chain.
                  declare
                     Hidden : constant Natural :=
                       Concatenations.Shadows_On_Write (C, Member);
                  begin
                     if Hidden /= 0 then
                        Put_Line
                          ("hides          part" & Natural'Image (Hidden) &
                           " " & Concatenations.Part_Kind (C, Hidden) &
                           ", which holds a member of that name: it stays" &
                           " there and is no longer reached through this" &
                           " concatenation");
                     end if;
                  end;
                  declare
                     A : Members.Member_Attributes;
                  begin
                     A.Octet_Length :=
                       Whole_File (Ada.Command_Line.Argument (3))'Length;
                     if Concatenations.Has_Member (C, Member)
                       and then Concatenations.Part_Holding (C, Member) = 1
                     then
                        Concatenations.Replace_Member
                          (C, Member,
                           Whole_File (Ada.Command_Line.Argument (3)), A);
                        Put_Line ("replaced       " & Member);
                     else
                        Concatenations.Add_Member
                          (C, Member,
                           Whole_File (Ada.Command_Line.Argument (3)), A);
                        Put_Line ("added          " & Member);
                     end if;
                  end;
               else
                  Concatenations.Delete_Member (C, Member);
                  Put_Line ("deleted        " & Member);
               end if;
               Concatenations.Save (C);
            end;
         end;

      elsif Command = "--records" then
         --  The member read as records, by what its entry records: the
         --  record format, the record length and the code page. Nothing is
         --  guessed, so a member missing any of them is told what is
         --  missing rather than read wrongly.
         if Ada.Command_Line.Argument_Count < 3 then
            Usage;
            return;
         end if;
         declare
            L      : constant Libraries.PDS.Handle :=
              Libraries.PDS.Open (Path);
            Member : constant String := Ada.Command_Line.Argument (3);
            A      : constant Members.Member_Attributes :=
              Libraries.PDS.Attributes (L, Member);
            Text   : constant String := Libraries.PDS.Content (L, Member);
            Length : constant Natural := Libraries.PDS.Length_Of (L, Member);
            Data   : Record_IO.Octets (1 .. Text'Length);
            Layout : Record_IO.Format;
         begin
            case A.Format is
               when Members.Fixed       => Layout := Record_IO.Fixed;
               when Members.Variable    => Layout := Record_IO.Variable;
               when Members.Undefined   => Layout := Record_IO.Undefined;
               when Members.Unspecified =>
                  Put_Line (Standard_Error,
                            "member " &
                            Libraries.PDS.Canonical_Name (L, Member) &
                            " has no record format recorded, and a record" &
                            " format is recorded rather than worked out" &
                            " from the octets: --set the library's member" &
                            " recfm=F, V or U first");
                  Ada.Command_Line.Set_Exit_Status (2);
                  return;
            end case;

            for I in 1 .. Text'Length loop
               Data (I) := Record_IO.Octet
                 (Character'Pos (Text (Text'First + I - 1)));
            end loop;

            declare
               R : constant Record_IO.Reader :=
                 Record_IO.Open (Data, Layout, Length);
               Page : Code_Pages.Page_Access := null;
            begin
               --  A code page is the member's or the library's business, not
               --  this utility's: where none is recorded the octets are
               --  shown as octets.
               if A.Page_Length /= 0 then
                  Page := Code_Pages.Load
                    (A.Page (1 .. A.Page_Length), Table_Directory);
               end if;

               Put_Line ("records         " &
                         Ada.Strings.Fixed.Trim
                           (Natural'Image (Record_IO.Count (R)),
                            Ada.Strings.Both));
               Put_Line ("code-page       " &
                         (if Page = null then "none recorded: octets shown"
                          else A.Page (1 .. A.Page_Length)));
               for I in 1 .. Record_IO.Count (R) loop
                  declare
                     This : constant Record_IO.Octets :=
                       Record_IO.Record_Octets (R, I);
                  begin
                     Put (Ada.Strings.Fixed.Trim
                            (Natural'Image (I), Ada.Strings.Both) & " " &
                          Ada.Strings.Fixed.Trim
                            (Natural'Image (This'Length), Ada.Strings.Both) &
                          " ");
                     if Page = null then
                        Put_Line (Hex_Of (This));
                     else
                        Put_Line (Record_IO.Text (Page, This));
                     end if;
                  end;
               end loop;
            end;
         end;

      elsif Command = "--generations" then
         --  How many generations of this member are kept, and how many the
         --  library's definition allows.
         if Ada.Command_Line.Argument_Count < 3 then
            Usage;
            return;
         end if;
         declare
            L      : constant Libraries.PDS.Handle :=
              Libraries.PDS.Open (Path);
            Member : constant String := Ada.Command_Line.Argument (3);
         begin
            Put_Line ("kept           " &
                      Ada.Strings.Fixed.Trim
                        (Natural'Image
                           (Libraries.PDS.Generation_Count (L, Member)),
                         Ada.Strings.Both));
            Put_Line ("library-keeps  " &
                      Ada.Strings.Fixed.Trim
                        (Natural'Image
                           (Libraries.PDS.Maximum_Generations (L)),
                         Ada.Strings.Both));
         end;

      elsif Command = "--generation" then
         --  What a generation holds: the copy that was current that many
         --  replacements ago.
         if Ada.Command_Line.Argument_Count < 4 then
            Usage;
            return;
         end if;
         declare
            L      : constant Libraries.PDS.Handle :=
              Libraries.PDS.Open (Path);
            Member : constant String := Ada.Command_Line.Argument (3);
            Back   : constant Positive :=
              Positive'Value (Ada.Command_Line.Argument (4));
         begin
            Put (Libraries.PDS.Generation_Content (L, Member, Back));
         end;

      elsif Command = "--recover" then
         --  Make a generation current again, as ISPF's recovery does.
         if Ada.Command_Line.Argument_Count < 4 then
            Usage;
            return;
         end if;
         declare
            L      : Libraries.PDS.Handle := Libraries.PDS.Open (Path);
            Member : constant String := Ada.Command_Line.Argument (3);
            Back   : constant Positive :=
              Positive'Value (Ada.Command_Line.Argument (4));
         begin
            --  No staging, and no copy of anything (Shmuel, 28 December
            --  2026: "refactor so library copy is not necessary"). A
            --  recovery is two renames in the library itself: what is
            --  current takes the next generation number and the wanted
            --  generation takes the member's name. The second rename undoes
            --  the first if it fails, so the library is either as it was or
            --  as it should be, and there is nothing in between to clean up.
            Libraries.PDS.Recover_Generation (L, Member, Back);
            Libraries.PDS.Save (L);
         end;

      elsif Command = "--space" then
         --  Where the space has gone, and what a compress would recover.
         declare
            L : constant Libraries.PDS.Handle := Libraries.PDS.Open (Path);
            function Count (N : Natural) return String is
              (Ada.Strings.Fixed.Trim (Natural'Image (N), Ada.Strings.Both));

            --  The device's own sector, or that there is none to ask.
            --  The volume underfoot, named only when it differs from the
            --  library's own unit.
            function Volume_Note (L : Libraries.PDS.Handle) return String is
              (if Libraries.PDS.Volume_Cluster_Octets (L) = 0
                 or else Libraries.PDS.Volume_Cluster_Octets (L) =
                         Libraries.PDS.Cluster_Octets (L)
               then ""
               else " (this volume allocates in " &
                    Count (Libraries.PDS.Volume_Cluster_Octets (L)) &
                    "; the library keeps the unit it was created with)");

            function Device (L : Libraries.PDS.Handle) return String is
              (if Libraries.PDS.Sector_Octets (L) = 0
               then "none: no device behind this file system"
               else Count (Libraries.PDS.Sector_Octets (L)) & " octets");
         begin
            --  The device's sector is information: it is reported where the
            --  device answered and as "none" where there is no device, and
            --  nothing is counted in it. The counts are clusters, the
            --  library's own allocation unit -- the cluster of the volume it
            --  was created on, which it carries with it (Shmuel, 28 December
            --  2026: "Count in clusters", and "The allocation unit is the
            --  cluster size when the library was created; it does not change
            --  if you copy it to another device"). Where the volume it is on
            --  now allocates otherwise, that is said too: the library is not
            --  wrong, but a user wondering why a member costs what it does
            --  should see both numbers.
            if Libraries.PDS.Cluster_Octets (L) = 0 then
               Put_Line ("space           not modelled: the file system did" &
                         " not say how it allocates");
            elsif Libraries.PDS.Allocation_Stale (L) then
               Put_Line ("space           not modelled: this library's" &
                         " allocation of " &
                         Count (Libraries.PDS.Allocated_Clusters (L)) &
                         " is stated in sectors, by an entry file of level" &
                         " 1, and a library is counted in clusters from" &
                         " level 2. Restate it with --set-library" &
                         " allocated=<clusters>");
               Put_Line ("device-sector   " & Device (L));
               Put_Line ("cluster-octets  " &
                         Count (Libraries.PDS.Cluster_Octets (L)) &
                         Volume_Note (L));
            elsif Libraries.PDS.Allocated_Clusters (L) = 0 then
               Put_Line ("space           not modelled: the library states" &
                         " no allocation");
               Put_Line ("device-sector   " & Device (L));
               Put_Line ("cluster-octets  " &
                         Count (Libraries.PDS.Cluster_Octets (L)) &
                         Volume_Note (L));
            else
               Put_Line ("device-sector   " & Device (L));
               Put_Line ("cluster-octets  " &
                         Count (Libraries.PDS.Cluster_Octets (L)) &
                         Volume_Note (L));
               Put_Line ("allocated       " &
                         Count (Libraries.PDS.Allocated_Clusters (L)));
               Put_Line ("used            " &
                         Count (Libraries.PDS.Used_Clusters (L)));
               Put_Line ("wasted          " &
                         Count (Libraries.PDS.Wasted_Clusters (L)));
               Put_Line ("free            " &
                         Count (Libraries.PDS.Free_Clusters (L)));
               Put_Line ("reuse           " &
                         (case Libraries.PDS.Reuse (L) is
                             when Libraries.PDS.Emulate_Compress =>
                                "after a compress (emulating the original)",
                             when Libraries.PDS.Reuse_At_Once => "at once, from the free list"));
            end if;
            Put_Line ("dirblocks       " &
                      Count (Libraries.PDS.Directory_Blocks (L)));
            Put_Line ("dir-octets      " &
                      Count (Libraries.PDS.Directory_Octets_Used (L)) & " of " &
                      Count (Libraries.PDS.Directory_Octets (L)));
            Put_Line ("members         " & Count (L.Member_Count));
         end;

      elsif Command = "--create" then
         --  Make a library and state what it carries. A library is a
         --  directory and an entry file, so creating one is making the
         --  directory and writing the entry file with the library's own
         --  fields -- nothing is allocated until a member is added.
         declare
            use Ada.Directories;
         begin
            if Exists (Path) then
               raise Constraint_Error
                 with Path & " exists already, as " &
                      (case Kind (Path) is
                          when Directory => "a directory: open it, or" &
                                            " create the library elsewhere",
                          when others => "a file, not a library");
            end if;
            Create_Path (Path);
            declare
               L : Libraries.PDS.Handle := Libraries.PDS.Open (Path);
            begin
               for I in 3 .. Ada.Command_Line.Argument_Count loop
                  Set_Library_Field (L, Ada.Command_Line.Argument (I));
               end loop;
               Libraries.PDS.Save (L);
               Put_Line ("created         " & Path);
               Put_Line ("kind            " & L.Kind);
               Put_Line ("members         0");
            exception
               when others =>
                  --  A field was refused, or the entry file could not be
                  --  written. The directory was made by this command and a
                  --  moment ago did not exist, so it goes with the failure
                  --  rather than being left as an empty library.
                  Discard (Path);
                  raise;
            end;
         end;

      elsif Command = "--copy" then
         --  Copy every member of one library into another, which is at once
         --  the answer to three things a caller wants (Shmuel, 28 December
         --  2026): a copy of a library; a copy that LINEARIZES, each member
         --  written in one run of clusters so that nothing is left waiting
         --  for a compress; and a copy from one archive format to another,
         --  since the source is read through the abstract class and may be
         --  of any kind this utility opens.
         --
         --  What it will cost is said before it is paid: where the target
         --  cannot keep a statistic the source has, the fields are named
         --  (pds/FORMATS.md 6) rather than quietly dropped.
         if Ada.Command_Line.Argument_Count < 3 then
            Usage;
            return;
         end if;
         declare
            use Ada.Directories;
            Target_Path : constant String := Ada.Command_Line.Argument (3);
            From        : constant Libraries.Library_Access :=
              Open_Library (Path);
            Waste_Before : constant Natural :=
              (if Exists (Path) and then Kind (Path) = Directory
               then Libraries.PDS.Wasted_Clusters (Libraries.PDS.Open (Path))
               else 0);
            Fresh : constant Boolean := not Exists (Target_Path);
            Lost  : Natural := 0;
            Copied : Natural := 0;
            Added    : Natural := 0;
            Replaced : Natural := 0;

            function Count (N : Natural) return String is
              (Ada.Strings.Fixed.Trim (Natural'Image (N), Ada.Strings.Both));
         begin
            if not Fresh and then Kind (Target_Path) /= Directory then
               raise Constraint_Error
                 with Target_Path & " is a file: a library is written as a" &
                      " directory whose files are the members";
            end if;

            --  Nothing is written into the target itself. The copy is built
            --  in a staging library beside it and put in place only when
            --  every member has been written, so that a copy which fails in
            --  the middle -- out of space, a directory full, a member that
            --  cannot be read -- leaves the target exactly as it was, and no
            --  half library anywhere (framework.md 8, rule 0d).
            if Exists (Staging_Path (Target_Path)) then
               raise Constraint_Error
                 with Staging_Path (Target_Path) & " is in the way: either" &
                      " another copy into " & Target_Path & " is running, or" &
                      " one was interrupted. Look at it, then remove it";
            end if;
            --  A target that is not there yet is built in the staging
            --  library and renamed into place, which costs nothing: there is
            --  no library to copy.
            --
            --  A target that IS there is written into directly, because
            --  staging it would mean copying somebody's whole library to add
            --  a few members to it (Shmuel, 28 December 2026: "refactor so
            --  library copy is not necessary"). What takes the place of the
            --  copy is a pre-flight, below: the room for every member, in
            --  the directory and in the data, is found before the first one
            --  is written, so the failure a merge actually meets -- not
            --  enough room -- happens while nothing has been written yet.
            --  Each member then lands whole or not at all, and the report
            --  says which ones landed.
            if Fresh then
               Create_Path (Staging_Path (Target_Path));
            end if;
            declare
               Writing_Into : constant String :=
                 (if Fresh then Staging_Path (Target_Path) else Target_Path);
               To : Libraries.PDS.Handle := Libraries.PDS.Open (Writing_Into);
               Keeps : constant Libraries.Statistics_Fidelity :=
                 To.Statistics_Of_Format;
               --  A library's own definition travels with it: its default
               --  record length, how many generations it keeps and how it
               --  reuses space are the library's, not any member's, so a copy
               --  that left them behind would not be a copy of the library
               --  (pds/REQUIREMENTS.md, "What the library carries"). Only a
               --  source that is a library of this kind has them to give; an
               --  archive states none, and then the target keeps its own.
               --
               --  ANY LIBRARY WITH ANY VOLUME (Shmuel, 28 December 2026: "a
               --  copy to a new pds should use the target volume's geometry,
               --  not take it from the source", and "orthogonality is a CS
               --  principle. support any instance of foo with any instance of
               --  bar"). The two independent things here are the library
               --  being copied, which carries the cluster size of the volume
               --  it was created on, and the volume being written to, which
               --  has its own. Every pairing must work, not the diagonal
               --  where the two agree. What a library carries therefore falls
               --  into two kinds, and one step cannot carry both:
               --
               --    LOGICAL -- lrecl, maxgens, reuse, dirblocks. Properties of
               --      the library itself, in units of their own, true wherever
               --      it sits. These travel.
               --    PHYSICAL -- the allocation, counted in CLUSTERS, which is
               --      the unit of the volume the library was created on. A
               --      number of clusters means nothing away from that volume,
               --      so it is NOT carried: what is carried is the room it
               --      stood for, in octets, which the target then expresses in
               --      its own cluster size.
               Source_Is_A_PDS : constant Boolean :=
                 Exists (Path) and then Kind (Path) = Directory;
               Target_Cluster : constant Natural :=
                 Libraries.PDS.Cluster_Octets (To);
               Converted : Boolean := False;   --  the room was restated
               Room_Lost : Boolean := False;   --  one side has no geometry
               Source_Cluster : Natural := 0;
               Source_Clusters : Natural := 0;
               Target_Clusters : Natural := 0;
            begin
               --  ONLY INTO A LIBRARY THIS COMMAND MADE (the principle of
               --  least astonishment, Shmuel, 28 December 2026). A library
               --  that was already there is somebody's: its record length,
               --  the generations it keeps and how it reuses space are
               --  decisions that were made about it, and copying members in
               --  is not licence to change what the library IS. A library
               --  this command created has no decisions of its own yet, so it
               --  takes the source's -- which is what a user asking for a
               --  copy means by one.
               if Source_Is_A_PDS and then Fresh then
                  declare
                     S : constant Libraries.PDS.Handle :=
                       Libraries.PDS.Open (Path);
                  begin
                     Libraries.PDS.Set_Default_Length
                       (To, Libraries.PDS.Default_Length (S));
                     Libraries.PDS.Set_Maximum_Generations
                       (To, Libraries.PDS.Maximum_Generations (S));
                     Libraries.PDS.Set_Reuse (To, Libraries.PDS.Reuse (S));
                     --  Logical, and therefore carried as it stands: a
                     --  directory block is 256 octets by the original's
                     --  definition, not by any volume's.
                     Libraries.PDS.Set_Directory_Blocks
                       (To, Libraries.PDS.Directory_Blocks (S));

                     --  Physical, and therefore restated. The room the source
                     --  was given is its clusters times its cluster size; the
                     --  target expresses that room in the cluster size of the
                     --  volume it is on, rounding up, because a part cluster
                     --  is a cluster. Only into a library this command
                     --  created: one that was already there has an allocation
                     --  of somebody's choosing, and a copy into it is not
                     --  licence to change it.
                     --  The room the source was given, restated below in
                     --  the unit of the volume this copy is on.
                     begin
                        Source_Cluster := Libraries.PDS.Cluster_Octets (S);
                        Source_Clusters :=
                          Libraries.PDS.Allocated_Clusters (S);
                        if Source_Clusters = 0 then
                           null;   --  the source states no allocation; so
                                   --  does the copy, and --space says so
                        elsif Source_Cluster = 0 or else Target_Cluster = 0
                        then
                           --  One of the two file systems did not say how it
                           --  allocates, so there is no honest conversion.
                           --  Nothing is set, and the report says why: a
                           --  guessed allocation is worse than none.
                           Room_Lost := True;
                        else
                           Target_Clusters :=
                             (Source_Clusters * Source_Cluster
                              + Target_Cluster - 1) / Target_Cluster;
                           Libraries.PDS.Set_Allocated_Clusters
                             (To, Target_Clusters);
                           Converted := True;
                        end if;
                     end;
                  end;
               end if;
               --  THE ROOM FOR ALL OF IT, BEFORE ANY OF IT (what takes the
               --  place of copying the library). A merge into a library that
               --  is already there is written into it directly, so the one
               --  failure it is likely to meet -- not enough room -- is
               --  found here, while nothing has been written and the
               --  library is still untouched. A member that is being
               --  replaced is charged at its new length; one that is new is
               --  charged whole.
               if not Fresh and then Libraries.PDS.Allocated_Clusters (To) /= 0
               then
                  declare
                     Needed : Natural := 0;
                  begin
                     for I in 1 .. From.Member_Count loop
                        Needed := Needed + Libraries.PDS.Clusters_For
                          (To, From.Content (From.Member_Name (I))'Length);
                     end loop;
                     if Needed > Libraries.PDS.Free_Clusters (To) then
                        --  The library's own exception, so that a refusal
                        --  for want of room reads the same whichever command
                        --  met it.
                        raise Libraries.PDS.Out_Of_Space
                          with "the copy needs" & Natural'Image (Needed) &
                               " clusters of" &
                               Natural'Image
                                 (Libraries.PDS.Cluster_Octets (To)) &
                               " octets and " & Target_Path & " has" &
                               Natural'Image
                                 (Libraries.PDS.Free_Clusters (To)) &
                               " free: nothing has been written, and the" &
                               " library is as it was";
                     end if;
                  end;
               end if;

               --  In the order the source keeps, so that a listing of the
               --  copy reads as the original did.
               for I in 1 .. From.Member_Count loop
                  declare
                     Name : constant String := From.Member_Name (I);
                     A    : constant Members.Member_Attributes :=
                       From.Attributes (Name);
                     Data : constant String := From.Content (Name);
                  begin
                     if To.Has_Member (Name) then
                        Libraries.PDS.Replace_Member (To, Name, Data, A);
                        Replaced := Replaced + 1;
                     else
                        Libraries.PDS.Add_Member (To, Name, Data, A);
                        Added := Added + 1;
                     end if;
                     Copied := Copied + 1;
                     if A.Has_Stats then
                        for F in Libraries.Statistic_Field loop
                           if Libraries."=" (Keeps (F), Libraries.Absent) then
                              Lost := Lost + 1;
                           end if;
                        end loop;
                     end if;
                  end;
               end loop;
               Libraries.PDS.Save (To);
               if Fresh then
                  Put_In_Place (Staging_Path (Target_Path), Target_Path);
               end if;

               Put_Line ("from            " & Path & " (" & From.Kind & ")");
               Put_Line ("to              " & Target_Path & " (" & To.Kind &
                         (if Fresh then ", created)" else ")"));
               --  What happened to the target, in the words for it: a copy
               --  into a library that is already there MERGES, which is what
               --  the original's own utility does, and a user who did not
               --  mean to merge sees it here rather than discovering it in
               --  the listing.
               Put_Line ("members         " & Count (Copied) &
                         (if Replaced = 0 then ""
                          else ": " & Count (Added) & " added, " &
                               Count (Replaced) &
                               " replaced in a library that was already" &
                               " there"));
               --  The linearization, in the numbers that show it: every
               --  member is written once, in one run, so the copy starts
               --  with no waste whatever the source had.
               Put_Line ("runs            " & Count (Copied) &
                         ": one for each member");
               Put_Line ("waste-before    " & Count (Waste_Before) &
                         (if Waste_Before = 0 then " clusters"
                          else " clusters, awaiting a compress"));
               Put_Line ("waste-after     " &
                         Count (Libraries.PDS.Wasted_Clusters (To)) &
                         " clusters");
               --  The two dimensions are reported apart, because they
               --  travelled differently.
               Put_Line ("definition      " &
                         (if not Fresh
                          then "untouched: the target was already there, and" &
                               " its lrecl, maxgens and reuse are its own"
                          elsif Source_Is_A_PDS
                          then "carried: lrecl, maxgens, reuse, dirblocks"
                          else "the source is a " & From.Kind &
                               " and states none; the target keeps its own"));
               Put_Line ("geometry        " &
                         (if Target_Cluster = 0
                          then "not modelled: this file system did not say" &
                               " how it allocates"
                          else Count (Target_Cluster) &
                               " octets to the cluster, from the volume the" &
                               " copy is on"));
               Put_Line ("allocation      " &
                         (if not Fresh
                          then "untouched: the target was already there"
                          elsif not Source_Is_A_PDS
                          then "none stated: the source is a " & From.Kind
                          elsif Room_Lost
                          then "not stated: the source has " &
                               Count (Source_Clusters) & " clusters and one" &
                               " of the two file systems did not say how it" &
                               " allocates, so the room cannot be restated" &
                               " here. Give it with --set-library" &
                               " allocated=<clusters>"
                          elsif Converted
                          then Count (Target_Clusters) & " clusters of " &
                               Count (Target_Cluster) & ", for the " &
                               Count (Source_Clusters) & " of " &
                               Count (Source_Cluster) &
                               " the source was given" &
                               (if Source_Cluster = Target_Cluster
                                then " (the same unit)"
                                else " (the same room, restated)")
                          else "none: the source states none"));
               Put_Line ("statistics      " &
                         (if Libraries."=" (From.Statistics_Held,
                                            Libraries.None)
                          then "none in the source to carry"
                          elsif Lost = 0 then "kept: " & To.Statistics_Mapping
                          else Count (Lost) & " field values dropped: the" &
                               " target keeps none of them"));
            exception
               when E : others =>
                  --  Whatever went wrong, the staging library goes and the
                  --  target is as it was. The diagnostic that comes out is
                  --  the real one, in the names the user used: nothing here
                  --  may raise over it.
                  Discard (Staging_Path (Target_Path));
                  Re_Raise_About (E, Staging_Path (Target_Path),
                                  Target_Path);
            end;
         exception
            when E : others =>
               Discard (Staging_Path (Target_Path));
               Re_Raise_About (E, Staging_Path (Target_Path), Target_Path);
         end;

      elsif Command = "--format" then
         --  What this format can and cannot keep, for a caller that is about
         --  to write into it: the kind, what it cannot represent at all, and
         --  the statistics contract field by field (libraries.ads,
         --  pds/FORMATS.md). Answered for any format this utility can open.
         declare
            L : constant Libraries.Library_Access := Open_Library (Path);
            Held : constant Libraries.Statistics_Support :=
              L.Statistics_Held;
            Fidelity : constant Libraries.Statistics_Fidelity :=
              L.Statistics_Of_Format;
            function Field_Name (F : Libraries.Statistic_Field) return String
            is
              (Ada.Characters.Handling.To_Lower
                 (Ada.Strings.Fixed.Translate
                    (Libraries.Statistic_Field'Image (F),
                     Ada.Strings.Maps.To_Mapping ("_", "-"))));
         begin
            Put_Line ("kind            " & L.Kind);
            Put_Line ("cannot-hold     " &
                      (if L.Cannot_Represent = "" then "nothing"
                       else L.Cannot_Represent));
            Put_Line ("statistics      " &
                      Ada.Characters.Handling.To_Lower
                        (Libraries.Statistics_Support'Image (Held)));
            if Libraries."/=" (Held, Libraries.None) then
               Put_Line ("mapping         " & L.Statistics_Mapping);
               for F in Libraries.Statistic_Field loop
                  Put_Line ("  " & Field_Name (F) &
                            [1 .. 22 - Field_Name (F)'Length => ' '] &
                            Ada.Characters.Handling.To_Lower
                              (Libraries.Field_Fidelity'Image (Fidelity (F))));
               end loop;
            end if;
         end;

      elsif Command = "--compress" then
         declare
            L         : Libraries.PDS.Handle := Libraries.PDS.Open (Path);
            Reclaimed : constant Natural := Libraries.PDS.Compress (L);
         begin
            Libraries.PDS.Save (L);
            --  Clusters, the unit a library is counted in, and the unit
            --  --space reports. It said "sectors" until 28 December 2026,
            --  which was a survivor of the rename and told the user a number
            --  in a unit nothing here charges in.
            Put_Line ("reclaimed" & Natural'Image (Reclaimed) &
                      " clusters of" &
                      Natural'Image (Libraries.PDS.Cluster_Octets (L)) &
                      " octets");
         end;

      elsif Command = "--delete" then
         if Ada.Command_Line.Argument_Count < 3 then
            Usage;
            return;
         end if;
         declare
            L : Libraries.PDS.Handle := Libraries.PDS.Open (Path);
         begin
            Libraries.PDS.Delete_Member
              (L, Ada.Command_Line.Argument (3));
            Libraries.PDS.Save (L);
         end;

      elsif Command = "--add" or else Command = "--replace" then
         --  The content comes from a file, as a utility's does: pdsutil is
         --  not an editor, and the editors' workspace is where lines are
         --  handled (framework.md 4.2).
         if Ada.Command_Line.Argument_Count < 4 then
            Usage;
            return;
         end if;
         declare
            L      : Libraries.PDS.Handle := Libraries.PDS.Open (Path);
            Member : constant String := Ada.Command_Line.Argument (3);
            From   : constant String := Ada.Command_Line.Argument (4);
            Text   : constant String := Whole_File (From);
            A      : Members.Member_Attributes;
         begin
            if Command = "--add" then
               Libraries.PDS.Add_Member (L, Member, Text, A);
            else
               A := Libraries.PDS.Attributes (L, Member);
               Libraries.PDS.Replace_Member (L, Member, Text, A);
            end if;
            Libraries.PDS.Save (L);
         end;

      elsif Command = "--set-library" then
         --  What the library carries, as against what a member carries: its
         --  default record length and how many generations it keeps
         --  (pds/REQUIREMENTS.md).
         if Ada.Command_Line.Argument_Count < 3 then
            Usage;
            return;
         end if;
         declare
            L : Libraries.PDS.Handle := Libraries.PDS.Open (Path);
         begin
            for I in 3 .. Ada.Command_Line.Argument_Count loop
               Set_Library_Field (L, Ada.Command_Line.Argument (I));
            end loop;
            Libraries.PDS.Save (L);
         end;

      elsif Command = "--set" then
         if Ada.Command_Line.Argument_Count < 4 then
            Usage;
            return;
         end if;
         declare
            L      : Libraries.PDS.Handle := Libraries.PDS.Open (Path);
            Member : constant String := Ada.Command_Line.Argument (3);
            A      : Members.Member_Attributes :=
              Libraries.PDS.Attributes (L, Member);
         begin
            for I in 4 .. Ada.Command_Line.Argument_Count loop
               declare
                  Pair : constant String := Ada.Command_Line.Argument (I);
                  At_Eq : constant Natural :=
                    Ada.Strings.Fixed.Index (Pair, "=");
               begin
                  if At_Eq = 0 then
                     raise Constraint_Error
                       with "expected field=value, not " & Pair;
                  end if;
                  Apply (A,
                         Pair (Pair'First .. At_Eq - 1),
                         Pair (At_Eq + 1 .. Pair'Last));
               end;
            end loop;
            Libraries.PDS.Set_Attributes (L, Member, A);
            Libraries.PDS.Save (L);
         end;

      else
         Usage;
         return;
      end if;
   end;

exception
   when E : Libraries.Not_Found | Libraries.Malformed
          | Libraries.Not_A_Library =>
      Put_Line (Standard_Error, Diagnostics.Text_Of (E));
      Ada.Command_Line.Set_Exit_Status (1);
   when E : others =>
      Put_Line (Standard_Error,
                Ada.Exceptions.Exception_Name (E) & ": " &
                Diagnostics.Text_Of (E));
      Ada.Command_Line.Set_Exit_Status (1);
end Pdsutil;
