--  t_kinds.adb -- Shmuel's four kinds of source, 27 December 2026:
--
--      source
--          concatenation member
--          unsequenced stream
--          sequenced stream
--          wylbur stream
--
--  What the stream kinds differ in is numbering, so that is what this holds
--  them to: an unsequenced stream has no numbers at all; a sequenced
--  stream's numbers come out of a fixed column range and out of the text; a
--  member takes its octets from the library and its attributes with them.
--  Each kind is asked what it is, since a caller shows that to a user.
--
--  The WYLBUR kind is NOT here. Its test holds the Ada decoder against the
--  tools repository's own ooRexx encoder (wylbur.cls), so that the two
--  implementations are checked against each other rather than against my
--  reading of the format -- crossing from one language to the other IS that
--  test's subject, which is the one thing framework.md section 8, rule 13
--  leaves to a process boundary. It stays in tests/pds/t-kinds.rex.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Command_Line;        use Ada.Command_Line;
with Ada.Directories;         use Ada.Directories;
with Ada.Streams.Stream_IO;
with Checks;                  use Checks;
with Libraries;
with Libraries.PDS;
with Members;
with Numbering;
with Sources;
with Sources.Opening;
with Sources.Sequenced;
with Sources.Streamed;
with Sources.Unsequenced;

procedure T_Kinds is

   Work : constant String :=
     Compose (Compose (Compose (Compose (Current_Directory, "build"), "pds"),
                       "tests"),
              "kinds");

   Plain : constant Members.Member_Attributes := (others => <>);

   procedure Write_File (Name : String; Text : String) is
      use Ada.Streams.Stream_IO;
      File : File_Type;
   begin
      Create (File, Out_File, Compose (Work, Name));
      String'Write (Stream (File), Text);
      Close (File);
   end Write_File;

   --  A record of 80 columns with its sequence number in the last eight,
   --  six digits and a two-digit modification level as a member with
   --  statistics has them (SC19-3621-70).
   function Numbered (Text : String; Number : String) return String is
      Record_Image : String (1 .. 80) := [others => ' '];
   begin
      Record_Image (1 .. Text'Length) := Text;
      Record_Image (73 .. 80) := Number;
      return Record_Image;
   end Numbered;

begin
   if Exists (Work) then
      Delete_Tree (Work);
   end if;
   Create_Path (Work);

   ------------------------------------------------------------------
   --  An unsequenced stream: the file divided on line ends, with no
   --  numbers at all -- not numbers that happen to be zero.
   ------------------------------------------------------------------
   declare
      Path : constant String := Compose (Work, "plain.txt");
   begin
      Write_File ("plain.txt",
                  "the first line" & ASCII.LF &
                  "the second line" & ASCII.LF &
                  "the third line" & ASCII.LF);
      declare
         S : constant Sources.Unsequenced.Handle :=
           Sources.Unsequenced.Open (Path);
         Which : Sources.Source'Class renames Sources.Source'Class (S);
      begin
         Check ("an unsequenced stream says what it is",
                Sources.Kind (Which), "unsequenced stream");
         Check ("its lines are the file divided on line ends",
                Sources.Line_Count (Which), 3);
         Check ("and each line is its whole text",
                Sources.Line_Text (Which, 2), "the second line");
         Check ("it has no numbers at all",
                Sources.Has_Sequence_Numbers (Which), False);
         Check ("so a line's number is none, and not zero",
                Sources.Image (Sources.Sequence_Number_Of (Which, 1)),
                "none");
         Check ("which the type says outright, and not by a value",
                Sources.Has_Number (Sources.Sequence_Number_Of (Which, 1)),
                False);
      end;
   end;

   ------------------------------------------------------------------
   --  A sequenced stream: the number comes out of a fixed column
   --  range AND out of the text, so that renumbering cannot change
   --  what a line says.
   ------------------------------------------------------------------
   declare
      Path  : constant String := Compose (Work, "seq.txt");
      Where : constant Numbering.Field :=
        Numbering.Number_Field (Members.Fixed, 80, With_Statistics => True);
   begin
      Write_File ("seq.txt",
                  Numbered ("THE FIRST LINE", "00010001") & ASCII.LF &
                  Numbered ("THE SECOND LINE", "00020002") & ASCII.LF);
      declare
         S : constant Sources.Sequenced.Handle :=
           Sources.Sequenced.Open (Path,
                                   Sources.Sequenced.Column (Where.First),
                                   Sources.Sequenced.Column (Where.Last));
         Which : Sources.Source'Class renames Sources.Source'Class (S);
      begin
         Check ("a sequenced stream says what it is",
                Sources.Kind (Which), "sequenced stream");
         Check ("it has numbers", Sources.Has_Sequence_Numbers (Which), True);
         --  The number is kept in thousandths, as WYLBUR's is, and SHOWN as
         --  the scheme shows it: whole, because an ISPF sequence number is
         --  digits in columns of the record and cannot have a fraction.
         Check ("read from the field, whole lines in thousandths",
                Natural (Sources.In_Thousandths
                           (Sources.Sequence_Number_Of (Which, 1))),
                100_000);
         Check ("and shown whole, as ISPF writes it",
                Sources.Shown (Which, 1), "100");
         Check ("its numbers are whole, as the field holds them",
                Sources.Scheme'Image
                  (Sources.Sequence_Number_Of (Which, 1).Of_Scheme),
                Sources.Scheme'Image (Sources.Whole_Lines));
         Check ("and the second line's own number",
                Sources.Shown (Which, 2), "200");

         --  Out of the text: the line is what the line says, and no caller
         --  has to know which columns to drop.
         Check ("the number is not in the line's text",
                Sources.Line_Text (Which, 1)
                  (1 .. 14),
                "THE FIRST LINE");
         Check ("the text ends where the field begins",
                Sources.Line_Text (Which, 1)'Length, 72);

         --  The physical line is where the line sits, which is a different
         --  datum from the number stored in the field: ISPF shows it when
         --  NUM is OFF, and it changes the moment a line is inserted.
         Check ("the second line is physically the second",
                Natural (Sources.Physical_Line (Which, 2)), 2);
         Check ("whatever its stored number says",
                Sources.Image (Sources.Sequence_Number_Of (Which, 2)),
                "200");
      end;
   end;

   ------------------------------------------------------------------
   --  A concatenation member: the octets come from the library, and
   --  the member's attributes come with them -- so a member's record
   --  format and code page are not lost by reading it as a stream.
   ------------------------------------------------------------------
   declare
      Lib_Path : constant String := Compose (Work, "LIB");
      Attr     : Members.Member_Attributes := Plain;
   begin
      Create_Path (Lib_Path);
      Attr.Format := Members.Fixed;
      Attr.Length := 80;
      Attr.Numbers := Members.ISPF_Standard;
      --  Statistics it really has: Has_Stats is derived from the entry
      --  file's version field, not taken on trust, so a member said to have
      --  statistics without any has none when it is read again.
      Attr.Stats.Version := 1;
      Attr.Stats.Modification := 1;
      Attr.Has_Stats := True;

      declare
         L : Libraries.PDS.Handle := Libraries.PDS.Open (Lib_Path);
      begin
         Libraries.Add_Member
           (Libraries.Library'Class (L), "NUMBERED",
            Numbered ("A MEMBER LINE", "00010001") & ASCII.LF, Attr);
         Libraries.Add_Member
           (Libraries.Library'Class (L), "FLAT",
            "a flat member" & ASCII.LF, Plain);
         Libraries.Save (Libraries.Library'Class (L));
      end;

      --  Opened the way a formatter would: by name, with the library
      --  deciding which kind the member implies. A reader does not work
      --  that out for itself.
      declare
         L : aliased Libraries.PDS.Handle := Libraries.PDS.Open (Lib_Path);
         S : constant Sources.Source_Access :=
           Sources.Opening.Open (L'Unchecked_Access, "NUMBERED");
      begin
         Check ("a numbered member opens as the kind its numbering implies",
                Sources.Kind (S.all), "sequenced stream");
         --  With statistics the field is six digits and a two-digit
         --  modification level, so 00010001 is line 100 at level 01
         --  (SC19-3621-70).
         Check ("its number is read from the six digits the field gives it",
                Sources.Image (Sources.Sequence_Number_Of (S.all, 1)),
                "100");
         Check ("and the member's statistics came with it",
                Sources.Attributes (S.all).Has_Stats, True);
         Check ("and the member's record format came with it",
                Members.Record_Format'Image
                  (Sources.Attributes (S.all).Format),
                Members.Record_Format'Image (Members.Fixed));
      end;

      declare
         L : aliased Libraries.PDS.Handle := Libraries.PDS.Open (Lib_Path);
         S : constant Sources.Source_Access :=
           Sources.Opening.Open (L'Unchecked_Access, "FLAT");
      begin
         --  A member with no numbering is not a stream kind read over the
         --  octets: it is the member itself, which is where the octets came
         --  from (framework.md section 4.1, "The four kinds stand side by
         --  side, not crossed").
         Check ("a member with no numbering opens as the member kind",
                Sources.Kind (S.all), "concatenation member");
         Check ("and has no numbers",
                Sources.Has_Sequence_Numbers (S.all), False);
         Check ("so its lines are the octets the library holds",
                Sources.Line_Text (S.all, 1), "a flat member");
      end;

      --  The concatenation-member kind takes a chain, not a library, so it
      --  is tested where chains are built: tests/pds/t_concatenation.
   end;

   ------------------------------------------------------------------
   --  What counts as a stream (Shmuel, 28 December 2026: "For text
   --  file, special case nul, stream, tmp?"). The answer is no
   --  special case: the null device reads as an empty stream on
   --  either platform, and nothing about it is named in the code
   --  above the operating-system layer. The platforms disagree about
   --  what kind of thing it is -- Windows calls NUL an ordinary file,
   --  Linux calls /dev/null a special file -- and framework.md 9,
   --  "Ports", rule 3 forbids the same request answering differently
   --  on two platforms.
   --
   --  The pipe case stays in tests/pds/t-streams.rex: making a pipe
   --  takes a shell, so crossing to a process is that test's subject.
   ------------------------------------------------------------------
   declare
      Null_Device : constant String :=
        (if Exists ("/dev/null") then "/dev/null" else "NUL");
      S : constant Sources.Unsequenced.Handle :=
        Sources.Unsequenced.Open (Null_Device);
      Which : Sources.Source'Class renames Sources.Source'Class (S);
   begin
      Check ("the null device reads as a stream, not as a refusal",
             Sources.Kind (Which), "unsequenced stream");
      Check ("and it is empty", Sources.Line_Count (Which), 0);
      Check ("with nothing in its content", Sources.Content (Which), "");
   exception
      when Sources.Streamed.Not_A_Stream =>
         --  Reported, never passed over: this is the platform difference
         --  the rule forbids, and a skip here would hide it.
         Check ("the null device reads as a stream, not as a refusal",
                "refused as not a stream", "unsequenced stream");
   end;

   Set_Exit_Status (if Any_Failed then 1 else 0);
end T_Kinds;
