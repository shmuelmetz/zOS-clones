--  pdsutil -- the command that exercises the Libraries package, and the
--  way the ooRexx tests reach it.
--
--    pdsutil --list <library>
--    pdsutil --show <library> <member>     (a member of a concatenation)
--    pdsutil --show <stream>               (a stream: its own datum)
--    pdsutil --set  <library> <member> <field>=<value> ...
--    pdsutil --concat <library> <library> ...
--
--  Fields for --set: version, modification, created, changed, initial,
--  current, modified, userid, recfm, lrecl, codepage, codepage-origin.
--  A value of "." sets the field back to not known.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Ada.Command_Line;
with Ada.Text_IO;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Characters.Handling;
with Ada.Calendar.Formatting;
with Ada.Directories;
with Libraries;
with Libraries.PDS;
with Libraries.Tar;
with Streams;
with Concatenations;
with Sources;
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
   function Is_Stream (Path : String) return Boolean is
      use Ada.Directories;
   begin
      return Exists (Path)
        and then Kind (Path) = Ordinary_File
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
         Ada.Exceptions.Raise_Exception
           (Libraries.Not_A_Library'Identity,
            Path & " is not a library: a library is a directory (pds) or a" &
            " packed file (tar, and in time zip, gz, iebcopy)");
         return null;
      end if;
   end Open_Library;

   procedure Usage is
   begin
      Put_Line (Standard_Error, "usage:");
      Put_Line (Standard_Error, "  pdsutil --list <library>");
      Put_Line (Standard_Error,
                "  pdsutil --show <library> <member>   or   --show <stream>");
      Put_Line (Standard_Error,
                "  pdsutil --set  <library> <member> <field>=<value> ...");
      Put_Line (Standard_Error,
                "  pdsutil --concat <library> <library> ...");
      Put_Line (Standard_Error,
                "A source is a directory, a .tar archive, or a plain file.");
      Ada.Command_Line.Set_Exit_Status (2);
   end Usage;

   function Image (C : Members.Count) return String is
     (if C = Members.Unknown_Count then "unknown"
      else Ada.Strings.Fixed.Trim
             (Members.Count'Image (C), Ada.Strings.Both));

   procedure Show (Datum : Sources.Source) is
      A : constant Members.Member_Attributes := Sources.Attributes (Datum);
   begin
      Put_Line ("kind            " & Sources.Held_In (Datum));
      Put_Line ("cannot-hold     " &
                (if Sources.Cannot_Represent (Datum) = "" then "nothing"
                 else Sources.Cannot_Represent (Datum)));
      if Sources.Part_Number (Datum) /= 0 then
         Put_Line ("part            " &
                   Ada.Strings.Fixed.Trim
                     (Natural'Image (Sources.Part_Number (Datum)),
                      Ada.Strings.Both));
      end if;
      --  The spelling the container keeps, not the one typed on the command
      --  line: a caseless match must not hide which case is recorded.
      Put_Line ("member          " & Sources.Name (Datum));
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
      Put_Line ("bytes           " &
                (if A.Byte_Length = 0 then "unknown"
                 else Ada.Strings.Fixed.Trim
                        (Natural'Image (A.Byte_Length), Ada.Strings.Both)));
      if Sources.Held_By (Datum) /= null
        and then Sources.Held_By (Datum).all in Libraries.PDS.Handle'Class
      then
         Put_Line ("path            " &
                   Libraries.PDS.Member_Path
                     (Libraries.PDS.Handle (Sources.Held_By (Datum).all),
                      Sources.Name (Datum)));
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
            for I in 1 .. C.Member_Count loop
               declare
                  Name : constant String := C.Member_Name (I);
                  A    : constant Members.Member_Attributes :=
                    C.Attributes (Name);
               begin
                  Put_Line (Name & " " &
                            (if A.Has_Stats then "stats" else "no-stats"));
               end;
            end loop;
         end;

      elsif Command = "--show" then
         --  A text file needs no member name: it is its own datum. Anything
         --  else needs one, since a container has nothing picked out.
         if Ada.Command_Line.Argument_Count < 3
           and then not (Ada.Directories.Exists (Path)
                         and then Ada.Directories.Kind (Path) =
                                  Ada.Directories.Ordinary_File)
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
               Show (Sources.Open
                       (new Streams.Stream'(Streams.Open (Path))));
            else
               --  A member is read through a concatenation: one library is a
               --  concatenation of one part, as a DD naming one data set is.
               --  The two stay distinct types; the chain is not the library.
               declare
                  Chain : constant Concatenations.Chain_Access :=
                    new Concatenations.Chain;
               begin
                  Concatenations.Append (Chain.all, Open_Library (Path));
                  Show (Sources.Open (Chain, Member));
               end;
            end if;
         end;

      elsif Command = "--concat" then
         --  Parts of any kind, in search order: a directory, a tar, a plain
         --  file, in any mixture (Shmuel, 27 December 2026).
         declare
            C : Concatenations.Chain;
         begin
            for I in 2 .. Ada.Command_Line.Argument_Count loop
               Concatenations.Append
                 (C, Open_Library (Ada.Command_Line.Argument (I)));
            end loop;
            Put_Line ("parts          " &
                      Ada.Strings.Fixed.Trim
                        (Natural'Image (Concatenations.Part_Count (C)),
                         Ada.Strings.Both));
            for P in 1 .. Concatenations.Part_Count (C) loop
               Put_Line ("part" & Positive'Image (P) & "          " &
                         Concatenations.Part_Kind (C, P));
            end loop;
            Put_Line ("cannot-hold    " &
                      (if Concatenations.Cannot_Represent (C) = ""
                       then "nothing"
                       else Concatenations.Cannot_Represent (C)));
            for I in 1 .. Concatenations.Member_Count (C) loop
               declare
                  Name : constant String :=
                    Concatenations.Member_Name (C, I);
               begin
                  Put_Line
                    (Name & " from part" &
                     Natural'Image (Concatenations.Part_Holding (C, Name)) &
                     " " & Concatenations.Part_Kind
                             (C, Concatenations.Part_Holding (C, Name)));
               end;
            end loop;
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
      Put_Line (Standard_Error, Ada.Exceptions.Exception_Message (E));
      Ada.Command_Line.Set_Exit_Status (1);
   when E : others =>
      Put_Line (Standard_Error,
                Ada.Exceptions.Exception_Name (E) & ": " &
                Ada.Exceptions.Exception_Message (E));
      Ada.Command_Line.Set_Exit_Status (1);
end Pdsutil;
