--  t_library.adb -- the simulated partitioned data set: its members, what the
--  library carries beside them, the directory entry file, caseless lookup,
--  where a code page comes from, and what is refused. It calls Libraries.PDS
--  rather than driving pdsutil and parsing its report (framework.md section
--  8, rule 13).
--
--  A library here is a directory: its members are the files in it, and
--  PDSDIR is the directory entry file. The tests make one in the build tree,
--  write files into it, and open it the way a formatter or an editor would.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Command_Line;  use Ada.Command_Line;
with Ada.Directories;   use Ada.Directories;
with Ada.Text_IO;       use Ada.Text_IO;
with Checks;            use Checks;
with Diagnostics;
with Libraries;
with Libraries.PDS;
with Members;

use type Members.Count;

procedure T_Library is

   Work : constant String :=
     Compose (Compose (Compose (Compose (Current_Directory, "build"), "pds"),
                       "tests"),
              "library");

   procedure Write_File (Where : String; Name : String; Text : String) is
      File : File_Type;
   begin
      Create (File, Out_File, Compose (Where, Name));
      Put (File, Text);
      Close (File);
   end Write_File;

   --  A library of three members, made as a user would make one: files in a
   --  directory, with no entry file yet.
   procedure Fresh_Library (Path : String) is
   begin
      if Exists (Path) then
         Delete_Tree (Path);
      end if;
      Create_Path (Path);
      Write_File (Path, "ALPHA", "the first member" & ASCII.LF);
      Write_File (Path, "Beta", "the second member" & ASCII.LF);
      Write_File (Path, "GAMMA", "the third member" & ASCII.LF);
   end Fresh_Library;

   function Holds (L : Libraries.PDS.Handle; Name : String) return Boolean is
     (Libraries.Has_Member (Libraries.Library'Class (L), Name));

begin
   ------------------------------------------------------------------
   --  A directory with no entry file is a library. Its members simply
   --  have no statistics yet, which is not an error.
   ------------------------------------------------------------------
   declare
      Path : constant String := Compose (Work, "plain");
   begin
      Fresh_Library (Path);
      declare
         L : Libraries.PDS.Handle := Libraries.PDS.Open (Path);
         use Libraries;
      begin
         Check ("a directory with no entry file is a library",
                Member_Count (Library'Class (L)), 3);
         Check ("ALPHA is a member", Holds (L, "ALPHA"), True);
         Check ("Beta is a member", Holds (L, "BETA"), True);
         Check ("GAMMA is a member", Holds (L, "GAMMA"), True);
         Check ("and the entry file is not one of them",
                Holds (L, Libraries.PDS.Directory_Entry_Name), False);

         --  Everything not known is not known, rather than zero: a version
         --  of 0 and a line count of 0 are statements about a member, and
         --  this library has nothing to say about these.
         declare
            A : constant Members.Member_Attributes :=
              Attributes (Library'Class (L), "ALPHA");
         begin
            Check ("a file copied in has no statistics", A.Has_Stats, False);
            --  Unknown is Unknown_Count, which is Count'Last: a version of
            --  0 would be a statement about the member, and this library has
            --  none to make.
            Check ("its version is unknown, not zero",
                   A.Stats.Version = Members.Unknown_Count, True);
            Check ("and unknown is not zero",
                   A.Stats.Version = 0, False);
            Check ("nothing it says is worth recording",
                   Members.Says_Anything (A), False);
            Check ("its record format is unspecified",
                   A.Format'Image, Members.Record_Format'Image
                                     (Members.Unspecified));
            Check ("its code page is unset",
                   A.Page_Origin'Image, Members.Code_Page_Origin'Image
                                          (Members.Unset));
            Check ("and its length is not stated", A.Length, 0);
         end;
      end;
   end;

   ------------------------------------------------------------------
   --  Statistics survive a rewrite: set them, Save, and open again.
   ------------------------------------------------------------------
   declare
      Path : constant String := Compose (Work, "stats");
   begin
      Fresh_Library (Path);
      declare
         L : Libraries.PDS.Handle := Libraries.PDS.Open (Path);
         A : Members.Member_Attributes := Members.No_Attributes;
         use Libraries;
      begin
         A.Has_Stats        := True;
         A.Stats.Version      := 1;
         A.Stats.Modification := 7;
         A.Stats.Current_Lines := 42;
         A.Stats.Userid        := "SHMUEL  ";
         A.Stats.Userid_Length := 6;
         A.Format           := Members.Fixed;
         A.Length           := 80;
         Libraries.PDS.Set_Attributes (L, "ALPHA", A);
         Save (Library'Class (L));
         Check ("the directory entry file is written",
                Exists (Compose (Path, Libraries.PDS.Directory_Entry_Name)),
                True);
      end;

      declare
         L : Libraries.PDS.Handle := Libraries.PDS.Open (Path);
         A : constant Members.Member_Attributes :=
           Libraries.Attributes (Libraries.Library'Class (L), "ALPHA");
         B : constant Members.Member_Attributes :=
           Libraries.Attributes (Libraries.Library'Class (L), "BETA");
      begin
         Check ("the version survives a rewrite",
                Natural (A.Stats.Version), 1);
         Check ("so does the modification level",
                Natural (A.Stats.Modification), 7);
         Check ("so does the line count",
                Natural (A.Stats.Current_Lines), 42);
         Check ("so does the userid", A.Stats.Userid (1 .. 6), "SHMUEL");
         Check ("so does the record format",
                A.Format'Image, Members.Record_Format'Image (Members.Fixed));
         Check ("so does the record length", A.Length, 80);
         Check ("the member now has statistics", A.Has_Stats, True);
         Check ("a date never set is not a date", A.Stats.Has_Created,
                False);
         Check ("and the other members are untouched", B.Has_Stats, False);
      end;
   end;

   ------------------------------------------------------------------
   --  A member is found caselessly, and the name the caller gave is
   --  what comes back: a caseless file system and a case-keeping one
   --  must answer alike.
   ------------------------------------------------------------------
   declare
      Path : constant String := Compose (Work, "case");
   begin
      Fresh_Library (Path);
      declare
         L : Libraries.PDS.Handle := Libraries.PDS.Open (Path);
         use Libraries;
      begin
         Check ("a member is found caselessly", Holds (L, "alpha"), True);
         Check ("whatever case it has on disk", Holds (L, "beta"), True);
         Check ("the canonical name is the one on disk",
                Canonical_Name (Library'Class (L), "beta"), "Beta");
         Check ("and for a name already canonical",
                Canonical_Name (Library'Class (L), "ALPHA"), "ALPHA");
         --  A name the library has not got is refused, as Attributes and
         --  Content refuse it: see libraries.ads on Canonical_Name.
         declare
            Spelt : constant String :=
              Canonical_Name (Library'Class (L), "nosuch");
            pragma Unreferenced (Spelt);
         begin
            null;
         end;
         Failed_To_Raise ("a name the library has not got is refused");
      exception
         when E : Libraries.Not_Found =>
            Check_Said ("a name the library has not got is refused",
                        Diagnostics.Text_Of (E), "nosuch");
      end;
   end;

   ------------------------------------------------------------------
   --  The library carries a default record length, so that a library of
   --  FB 80 members states 80 once instead of eighty times.
   ------------------------------------------------------------------
   declare
      Path : constant String := Compose (Work, "default");
   begin
      Fresh_Library (Path);
      declare
         L : Libraries.PDS.Handle := Libraries.PDS.Open (Path);
         A : Members.Member_Attributes := Members.No_Attributes;
      begin
         Check ("a library states no default length to begin with",
                Libraries.PDS.Default_Length (L), 0);
         Check ("and a member's length is then simply not known",
                Libraries.PDS.Length_Of (L, "ALPHA"), 0);

         Libraries.PDS.Set_Default_Length (L, 80);
         Check ("a member takes the library's default",
                Libraries.PDS.Length_Of (L, "ALPHA"), 80);

         A.Length := 133;
         Libraries.PDS.Set_Attributes (L, "GAMMA", A);
         Check ("and its own length wins over the default",
                Libraries.PDS.Length_Of (L, "GAMMA"), 133);
         Check ("while the others keep the default",
                Libraries.PDS.Length_Of (L, "BETA"), 80);
      end;
   end;

   ------------------------------------------------------------------
   --  What is refused.
   ------------------------------------------------------------------
   declare
      Path : constant String := Compose (Work, "missing");
   begin
      Fresh_Library (Path);
      declare
         L : Libraries.PDS.Handle := Libraries.PDS.Open (Path);
      begin
         declare
            Text : constant String :=
              Libraries.Content (Libraries.Library'Class (L), "NOSUCH");
            pragma Unreferenced (Text);
         begin
            null;
         end;
         Failed_To_Raise ("asking for a member that is not there is refused");
      exception
         when E : Libraries.Not_Found =>
            Check_Said ("asking for a member that is not there is refused",
                        Diagnostics.Text_Of (E), "NOSUCH");
      end;
   end;

   declare
      --  An entry file whose second line does not parse. The refusal gives
      --  the line number and what was wrong, because a user has to find it
      --  in a file they can edit.
      Path : constant String := Compose (Work, "malformed");
   begin
      Fresh_Library (Path);
      --  The entry file as Save writes it -- "PDSDIR <level>", a comment,
      --  then one bar-separated line per member -- with a version that is
      --  not a number on line 2 of the data.
      Write_File (Path, Libraries.PDS.Directory_Entry_Name,
                  "PDSDIR 3 cluster=4096" & ASCII.LF
                  & "ALPHA|1|7|.|.|.|42|.|SHMUEL|F|80|.|.|none" & ASCII.LF
                  & "GAMMA|notanumber|7|.|.|.|42|.|SHMUEL|F|80|.|.|none"
                  & ASCII.LF);
      declare
         L : Libraries.PDS.Handle := Libraries.PDS.Open (Path);
         pragma Unreferenced (L);
      begin
         null;
      end;
      Failed_To_Raise ("a malformed entry file is refused");
   exception
      when E : Libraries.Malformed =>
         declare
            Said : constant String := Diagnostics.Text_Of (E);
         begin
            Check_Said ("a malformed entry file is refused", Said, "line 3");
            Check_Said ("and the refusal names what was wrong",
                        Said, "notanumber");
         end;
   end;

   Set_Exit_Status (if Any_Failed then 1 else 0);
end T_Library;
