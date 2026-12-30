--  t_properties.adb -- what the LIBRARY carries, what a member name may be,
--  and what each format says it can keep. It calls Libraries, Member_Names
--  and the holders rather than driving pdsutil and parsing its report
--  (framework.md section 8, rule 13).
--
--  Shmuel, 25 December 2026 (the original simulated-PDS todo) and his
--  corrections of 28 December: "Member names may use any Unicode
--  alphanumeric, #, $, @, _", "library carries default record length", and
--  "some, e.g., iebcopy, can carry ispf statistics, but others, e.g.,
--  directory, 7z, cannot. for those formats with A support, define
--  mappings." So a format answers before anything is written into it:
--  whether it keeps statistics at all, and where they go when it does.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Command_Line;  use Ada.Command_Line;
with Ada.Directories;   use Ada.Directories;
with Ada.Streams.Stream_IO;
with Checks;            use Checks;
with Diagnostics;
with Libraries;
with Libraries.PDS;
with Libraries.Tar;
with Member_Names;
with Members;

use type Libraries.Statistics_Support;

procedure T_Properties is

   Work : constant String :=
     Compose (Compose (Compose (Compose (Current_Directory, "build"), "pds"),
                       "tests"),
              "properties");

   Plain : constant Members.Member_Attributes := (others => <>);

   Lib_Path : constant String := Compose (Work, "LIB");

begin
   if Exists (Work) then
      Delete_Tree (Work);
   end if;
   Create_Path (Lib_Path);

   ------------------------------------------------------------------
   --  A member name: any Unicode alphanumeric, and # $ @ _ . Not a
   --  dot, which is what makes a generation file's name safe, and not
   --  longer than eight characters.
   ------------------------------------------------------------------
   Check ("a plain name is a member name",
          Member_Names.Is_Valid ("ALPHA"), True);
   Check ("the national characters are names too",
          Member_Names.Is_Valid ("A#$@_"), True);
   Check ("digits are allowed, and not only first",
          Member_Names.Is_Valid ("A1234567"), True);
   --  No length limit here, by design: "A length limit belongs to the
   --  format a member is written to -- eight octets in an IEBCOPY unload, as
   --  many as the file system allows in the working form -- and that is the
   --  writing library's to enforce and report" (member_names.ads).
   Check ("a name longer than eight characters is still a member name",
          Member_Names.Is_Valid ("ABCDEFGHI"), True);
   Check ("a name of nothing is not a name",
          Member_Names.Is_Valid (""), False);
   Check ("a dot is not in a member name, which is what keeps a"
         & " generation file from colliding with one",
          Member_Names.Is_Valid ("A.G01"), False);
   Check ("nor is a space", Member_Names.Is_Valid ("A B"), False);
   Check ("nor a path separator", Member_Names.Is_Valid ("A/B"), False);

   --  Why, not merely whether: a user who gets a refusal gets the reason.
   Check ("a refusal says what is wrong with the name",
          Member_Names.Why_Invalid ("A B") /= "", True);
   Check ("and a valid name has nothing wrong with it",
          Member_Names.Why_Invalid ("ALPHA"), "");

   declare
      procedure Try_Check (Name : String) is
      begin
         Member_Names.Check (Name);
      end Try_Check;
   begin
      Try_Check ("A B");
      Failed_To_Raise ("checking a name that is not one refuses it");
   exception
      when E : Member_Names.Bad_Name =>
         Check_Said ("the refusal quotes the name",
                     Diagnostics.Text_Of (E), "A B");
   end;

   ------------------------------------------------------------------
   --  What the library carries: a default record length and a number
   --  of generations, each 0 where nothing is recorded, which is not
   --  the same as zero.
   ------------------------------------------------------------------
   declare
      L : Libraries.PDS.Handle := Libraries.PDS.Open (Lib_Path);
   begin
      Check ("a new library records no default record length",
             Libraries.PDS.Default_Length (L), 0);

      Libraries.PDS.Set_Default_Length (L, 80);
      Check ("the library carries the default record length",
             Libraries.PDS.Default_Length (L), 80);

      --  A member added without a length of its own takes the library's.
      Libraries.Add_Member
        (Libraries.Library'Class (L), "ALPHA", "a line" & ASCII.LF, Plain);
      Check ("a member with no length of its own takes the library's",
             Libraries.PDS.Length_Of (L, "ALPHA"), 80);

      declare
         Own : Members.Member_Attributes := Plain;
      begin
         Own.Length := 133;
         Libraries.Add_Member
           (Libraries.Library'Class (L), "BETA", "a line" & ASCII.LF, Own);
         Check ("and a member with one keeps it",
                Libraries.PDS.Length_Of (L, "BETA"), 133);
      end;

      Libraries.Save (Libraries.Library'Class (L));
   end;

   declare
      L : constant Libraries.PDS.Handle := Libraries.PDS.Open (Lib_Path);
   begin
      Check ("the default record length is kept in the entry file",
             Libraries.PDS.Default_Length (L), 80);
      Check ("and so is a member's own length",
             Libraries.PDS.Length_Of (L, "BETA"), 133);
   end;

   ------------------------------------------------------------------
   --  What each format says it can keep, asked before anything is
   --  written into it.
   ------------------------------------------------------------------
   declare
      L : constant Libraries.PDS.Handle := Libraries.PDS.Open (Lib_Path);
   begin
      Check ("this project's own library format says what it is",
             Libraries.Kind (Libraries.Library'Class (L)), "pds");
      --  By extension, not natively: the working form is a bare directory,
      --  which has nowhere of its own to put statistics, and PDSDIR is this
      --  project's own addition beside it -- written by us, read by us.
      Check ("and keeps ISPF statistics by this project's own extension",
             Libraries.Statistics_Held (Libraries.Library'Class (L)) =
               Libraries.By_Extension,
             True);
      Check ("keeping every field, so nothing is lost in it",
             Libraries.Statistics_Fidelity'Image
               (Libraries.Statistics_Of_Format (Libraries.Library'Class (L))),
             Libraries.Statistics_Fidelity'Image (Libraries.All_Kept));
      Check ("so it says where each statistic goes",
             Libraries.Statistics_Mapping (Libraries.Library'Class (L)) /= "",
             True);
   end;

   declare
      use Ada.Streams.Stream_IO;
      Tar_Path : constant String := Compose (Work, "ARCHIVE.tar");
      File     : File_Type;
   begin
      --  An empty tar: two zero blocks, which is what the end of an archive
      --  looks like. A handle must have an archive to be a handle on.
      Create (File, Out_File, Tar_Path);
      String'Write (Stream (File), [1 .. 1024 => ASCII.NUL]);
      Close (File);

      --  A tar has room for data of a vendor's own, so this project defines
      --  what goes there: a pax header, written by us and ignored by
      --  everything else. The contract is the format's, so it is asked of
      --  the handle and not of what the archive happens to hold.
      declare
         A : constant Libraries.Tar.Handle := Libraries.Tar.Open (Tar_Path);
      begin
         Check ("a tar says what it is",
                Libraries.Kind (Libraries.Library'Class (A)), "tar");
         --  A plain tar keeps none, and says so rather than letting a
         --  caller discover the loss after writing: the pax-header
         --  vocabulary is defined in pds/FORMATS.md but not built for tar
         --  yet, which is what docs/INVENTORY.md says of it.
         Check ("a plain tar keeps no statistics",
                Libraries.Statistics_Held (Libraries.Library'Class (A)) =
                  Libraries.None,
                True);
         Check ("and says every field would be absent",
                Libraries.Statistics_Fidelity'Image
                  (Libraries.Statistics_Of_Format
                     (Libraries.Library'Class (A))),
                Libraries.Statistics_Fidelity'Image (Libraries.All_Absent));
         Check ("so it names no place for them",
                Libraries.Statistics_Mapping (Libraries.Library'Class (A)),
                "");
      end;
   end;

   Set_Exit_Status (if Any_Failed then 1 else 0);
end T_Properties;
