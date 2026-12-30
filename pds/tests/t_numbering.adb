--  t_numbering.adb -- ISPF and WYLBUR numbering: where a number sits, what is
--  text and what is a number, and what is refused rather than guessed. It
--  calls Numbering and Sources.Sequenced rather than driving pdsutil
--  (framework.md section 8, rule 13).
--
--  The rule these assertions are about is that a number in the record image
--  is not part of the text. A caller that asks for a line gets the line; the
--  number is asked for separately, or it would be formatted as data.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Command_Line;  use Ada.Command_Line;
with Ada.Directories;   use Ada.Directories;
with Ada.Streams.Stream_IO;
with Checks;            use Checks;
with Diagnostics;
with Members;
with Numbering;
with Sources;
with Sources.Sequenced;

use type Sources.Line_Number;
use type Sources.Modification_Level;

procedure T_Numbering is

   use all type Members.Numbering_Kind;
   use all type Members.Record_Format;

   Work : constant String :=
     Compose (Compose (Compose (Compose (Current_Directory, "build"), "pds"),
                       "tests"),
              "numbering");

   procedure Write_File (Name : String; Text : String) is
      use Ada.Streams.Stream_IO;
      File : File_Type;
   begin
      Create (File, Out_File, Compose (Work, Name));
      String'Write (Stream (File), Text);
      Close (File);
   end Write_File;

   --  A fixed-length record with the number in the last eight columns, as
   --  ISPF standard numbering puts it in a fixed-length member.
   function Trailing (Text : String; Number : String) return String is
      Line : String (1 .. 80) := [others => ' '];
   begin
      Line (1 .. Text'Length) := Text;
      Line (73 .. 80) := Number;
      return Line;
   end Trailing;

   --  Raised from a call, not from a declaration: an exception raised while
   --  elaborating a block's declarations propagates to the ENCLOSING block,
   --  past the handler written on the block itself.
   procedure Try_Standard_Field (Format : Members.Record_Format;
                                 Length : Natural) is
      F : constant Numbering.Field := Numbering.Standard_Field (Format, Length);
      pragma Unreferenced (F);
   begin
      raise Program_Error with "the standard field was answered";
   end Try_Standard_Field;

   procedure Try_Numbering (Text : String) is
      K : constant Members.Numbering_Kind := Numbering.Value (Text);
      pragma Unreferenced (K);
   begin
      raise Program_Error with "a numbering was answered";
   end Try_Numbering;

   --  A refusal raised in a declaration escapes the block's own handler, so
   --  each one is reached through a call, as this suite does elsewhere.
   procedure Try_In_Thousandths (N : Sources.Line_Number) is
      T : constant Sources.Thousandths := Sources.In_Thousandths (N);
      pragma Unreferenced (T);
   begin
      raise Program_Error with "a line with no number answered thousandths";
   end Try_In_Thousandths;

   procedure Try_Compare (A, B : Sources.Line_Number) is
      Less : constant Boolean := A < B;
      pragma Unreferenced (Less);
   begin
      raise Program_Error with "a line with no number was ordered";
   end Try_Compare;

   procedure Try_Whole (Lines : Natural) is
      N : constant Sources.Line_Number := Sources.Whole (Lines);
      pragma Unreferenced (N);
   begin
      raise Program_Error with "a number past the largest was answered";
   end Try_Whole;

   procedure Try_Number (Text : String) is
      N : constant Sources.Line_Number := Sources.Value (Text);
      pragma Unreferenced (N);
   begin
      raise Program_Error with "a number was answered";
   end Try_Number;

begin
   if Exists (Work) then
      Delete_Tree (Work);
   end if;
   Create_Path (Work);

   ------------------------------------------------------------------
   --  Where the field is. For the standard field the answer depends on
   --  the record format, which is why guessing it would put the number
   --  over the data.
   ------------------------------------------------------------------
   declare
      F : constant Numbering.Field := Numbering.Standard_Field (Fixed, 80);
   begin
      Check ("the standard field of a fixed-length record is the last eight",
             F.First, 73);
      Check ("ending at the record length", F.Last, 80);
   end;

   declare
      F : constant Numbering.Field :=
        Numbering.Standard_Field (Variable, 255);
   begin
      Check ("the standard field of a variable-length record is the first",
             F.First, 1);
      Check ("and is eight columns wide", F.Last, 8);
   end;

   declare
      F : constant Numbering.Field := Numbering.Cobol_Field;
   begin
      Check ("the COBOL field is columns 1 to 6", F.First, 1);
      Check ("the COBOL field ends at column 6", F.Last, 6);
   end;

   --  ISPF_Both carries two fields, and the standard one is what Field_Of
   --  answers: a caller wanting the COBOL field asks for it by name.
   declare
      F : constant Numbering.Field := Numbering.Field_Of (ISPF_Both, Fixed, 80);
   begin
      Check ("a member may carry both ISPF fields, and the standard one is"
             & " the default", F.First, 73);
   end;

   Check ("a kind that puts its number in the record says so",
          Numbering.In_The_Record (ISPF_Standard), True);
   Check ("WYLBUR numbering does not, since its numbers are beside the text",
          Numbering.In_The_Record (Wylbur), False);
   Check ("and an unnumbered member has no field at all",
          Numbering.In_The_Record (Unnumbered), False);

   --  The record format is needed for the standard field, so a member whose
   --  format is not known is refused rather than numbered over its data.
   begin
      Try_Standard_Field (Unspecified, 0);
      Failed_To_Raise ("the standard field with no record format is refused");
   exception
      when E : Numbering.Unknown_Placement =>
         Check_Said ("the standard field with no record format is refused",
                     Diagnostics.Text_Of (E), "record format");
   end;

   ------------------------------------------------------------------
   --  The names the entry file and the commands use.
   ------------------------------------------------------------------
   Check ("none is how an unnumbered member is written",
          Numbering.Image (Unnumbered), "none");
   Check ("std is the standard field", Numbering.Image (ISPF_Standard), "std");
   Check ("cob is the COBOL field", Numbering.Image (ISPF_Cobol), "cob");
   Check ("stdcob is both", Numbering.Image (ISPF_Both), "stdcob");
   Check ("wylbur is WYLBUR's own", Numbering.Image (Wylbur), "wylbur");
   Check ("and the names read back",
          Numbering.Value ("stdcob")'Image,
          Members.Numbering_Kind'Image (ISPF_Both));

   begin
      Try_Numbering ("sequential");
      Failed_To_Raise ("a numbering nobody defined is refused");
   exception
      when E : Numbering.Unknown_Numbering =>
         Check_Said ("a numbering nobody defined is refused",
                     Diagnostics.Text_Of (E), "sequential");
   end;

   ------------------------------------------------------------------
   --  Reading a numbered member: the number is read, and it is out of
   --  the text.
   ------------------------------------------------------------------
   declare
      Path : constant String := Compose (Work, "fixed.txt");
   begin
      Write_File ("fixed.txt",
                  Trailing ("THE FIRST LINE", "00000100") & ASCII.LF
                  & Trailing ("THE SECOND LINE", "00000200") & ASCII.LF);
      declare
         S : Sources.Sequenced.Handle := Sources.Sequenced.Open (Path, 73, 80);
      begin
         Sources.Sequenced.Parse (S);
         Check ("a numbered member is read as numbered",
                Sources.Has_Sequence_Numbers (Sources.Source'Class (S)), True);
         Check ("its lines are counted",
                Sources.Line_Count (Sources.Source'Class (S)), 2);

         --  Parsing again gives the same lines, not twice as many: Open
         --  parses, so a caller that calls Parse as well must not double
         --  the source.
         Sources.Sequenced.Parse (S);
         Check ("and parsing it again does not double them",
                Sources.Line_Count (Sources.Source'Class (S)), 2);
         Check ("its numbers are read",
                Sources.Image
                  (Sources.Sequence_Number_Of (Sources.Source'Class (S), 1)),
                "100");
         Check ("the second as well",
                Sources.Image
                  (Sources.Sequence_Number_Of (Sources.Source'Class (S), 2)),
                "200");
         Check ("and they are whole numbers, which is what the field holds",
                Sources.Scheme'Image
                  (Sources.Sequence_Number_Of
                     (Sources.Source'Class (S), 1).Of_Scheme),
                Sources.Scheme'Image (Sources.Whole_Lines));

         --  The number is not part of the line: a caller that formatted
         --  Line_Text would otherwise print 00100000 as data.
         Check ("and the number is out of the text",
                Sources.Line_Text (Sources.Source'Class (S), 1)
                  (1 .. 14), "THE FIRST LINE");
         Check ("the text stops where the field begins",
                Sources.Line_Text (Sources.Source'Class (S), 1)'Length, 72);
      end;
   end;

   declare
      --  A variable-length member numbers its first eight columns, so the
      --  text is what follows them.
      Path : constant String := Compose (Work, "variable.txt");
   begin
      Write_File ("variable.txt",
                  "00000100THE FIRST LINE" & ASCII.LF
                  & "00000200THE SECOND LINE" & ASCII.LF);
      declare
         S : Sources.Sequenced.Handle := Sources.Sequenced.Open (Path, 1, 8);
      begin
         Sources.Sequenced.Parse (S);
         Check ("a variable-length member's numbers are read",
                Sources.Image
                  (Sources.Sequence_Number_Of (Sources.Source'Class (S), 1)),
                "100");
         Check ("and the leading field is out of the text",
                Sources.Line_Text (Sources.Source'Class (S), 1),
                "THE FIRST LINE");
      end;
   end;

   ------------------------------------------------------------------
   --  What sits in the standard field depends on whether the member
   --  carries statistics: six digits and a two-digit modification
   --  level with them, eight digits without (SC19-3621-70, quoted in
   --  framework.md section 4.1).
   ------------------------------------------------------------------
   declare
      With_Stats : constant Numbering.Field :=
        Numbering.Number_Field (Fixed, 80, With_Statistics => True);
      Level      : constant Numbering.Field :=
        Numbering.Level_Field (Fixed, 80, With_Statistics => True);
      Without    : constant Numbering.Field :=
        Numbering.Number_Field (Fixed, 80, With_Statistics => False);
      No_Level   : constant Numbering.Field :=
        Numbering.Level_Field (Fixed, 80, With_Statistics => False);
   begin
      Check ("with statistics the number is six digits", With_Stats.First, 73);
      Check ("ending two columns short of the field", With_Stats.Last, 78);
      Check ("and the level is the last two", Level.First, 79);
      Check ("the level ends the field", Level.Last, 80);
      Check ("without statistics the number is all eight columns",
             Without.First, 73);
      Check ("to the end of the record", Without.Last, 80);
      Check ("and there is no level field at all",
             No_Level.Last < No_Level.First, True);
   end;

   declare
      --  00040002 is line 400 at modification level 02, not line 40_002.
      --  Reading all eight columns as the number gave the second, which is
      --  not a larger number but a different line (30 December 2026, Shmuel:
      --  "ISPF 6 + change level").
      Path : constant String := Compose (Work, "stats.txt");
      Where : constant Numbering.Field :=
        Numbering.Number_Field (Fixed, 80, With_Statistics => True);
   begin
      Write_File ("stats.txt",
                  Trailing ("A LINE WITH A LEVEL", "00040002") & ASCII.LF);
      declare
         S : constant Sources.Sequenced.Handle :=
           Sources.Sequenced.Open (Path,
                                   Sources.Sequenced.Column (Where.First),
                                   Sources.Sequenced.Column (Where.Last));
      begin
         Check ("a statistics-bearing field is read as six digits",
                Sources.Image
                  (Sources.Sequence_Number_Of (Sources.Source'Class (S), 1)),
                "400");
         Check ("and not as the whole eight, which would be another line",
                Sources.Image
                  (Sources.Sequence_Number_Of (Sources.Source'Class (S), 1))
                  = "40002", False);
      end;
   end;

   ------------------------------------------------------------------
   --  A number is thousandths, so that lines can be inserted between
   --  two that are next to each other.
   ------------------------------------------------------------------
   begin
      Check ("a number with no fraction is whole thousandths",
             Natural (Sources.In_Thousandths (Sources.Value ("100"))),
             100_000);
      Check ("and a fraction is thousandths of a line",
             Natural (Sources.In_Thousandths (Sources.Value ("100.500"))),
             100_500);
      Check ("which is how a line goes between two others",
             Sources.Value ("100.500") > Sources.Value ("100")
               and then Sources.Value ("100.500") < Sources.Value ("101"),
             True);

      --  The TEXT says which scheme a typed number is in.
      Check ("digits alone are a whole number",
             Sources.Scheme'Image (Sources.Value ("100").Of_Scheme),
             Sources.Scheme'Image (Sources.Whole_Lines));
      Check ("and a dot makes it WYLBUR's",
             Sources.Scheme'Image (Sources.Value ("100.500").Of_Scheme),
             Sources.Scheme'Image (Sources.Fractional));

      ---------------------------------------------------------------
      --  The three states are distinct in the TYPE, not by
      --  convention. Until 30 December 2026 a number was one scalar
      --  and no number was zero, so this suite had to assert that a
      --  line numbered zero could not be told from none and that no
      --  caller might print one for the other. It can be told now.
      ---------------------------------------------------------------
      Check ("no number at all shows as none",
             Sources.Image (Sources.No_Number), "none");
      Check ("a line numbered zero shows as zero",
             Sources.Image (Sources.Whole (0)), "0");
      Check ("and the two are not equal",
             Sources.No_Number = Sources.Whole (0), False);
      Check ("no number equals no number",
             Sources.No_Number = Sources.No_Number, True);
      begin
         Try_In_Thousandths (Sources.No_Number);
         Failed_To_Raise ("a line with no number holds no value to read");
      exception
         when E : Sources.No_Number_Held =>
            Check_Said ("a line with no number holds no value to read",
                        Diagnostics.Text_Of (E), "is not line zero");
      end;

      begin
         Try_Compare (Sources.No_Number, Sources.Whole (1));
         Failed_To_Raise ("and cannot be ordered against one that has");
      exception
         when E : Sources.No_Number_Held =>
            Check_Said ("and cannot be ordered against one that has",
                        Diagnostics.Text_Of (E), "nothing to order it by");
      end;

      --  A whole 100 and a fractional 100.000 are the same line written two
      --  ways, which is what one type in thousandths buys.
      Check ("the schemes compare with each other",
             Sources.Whole (100) = Sources.Fraction (100_000), True);
      Check ("and show themselves differently",
             Sources.Image (Sources.Whole (100)) & " " &
             Sources.Image (Sources.Fraction (100_000)), "100 100.000");

      --  The one type holds both numbering schemes (framework.md section
      --  4.1): WYLBUR's fractional numbers up to its own largest, and an
      --  ISPF field of eight whole digits.
      Check ("WYLBUR's largest number is held",
             Sources.Image (Sources.Fraction (99_999_999)), "99999.999");
      Check ("and so is the largest an eight-digit ISPF field can hold",
             Sources.Image (Sources.Whole (Sources.Largest_Whole_Lines)),
             "99999999");
      begin
         Try_Whole (Sources.Largest_Whole_Lines + 1);
         Failed_To_Raise ("past which a whole number is refused");
      exception
         when E : Sources.Not_A_Number =>
            Check_Said ("past which a whole number is refused, naming it",
                        Diagnostics.Text_Of (E), "100000000");
      end;
   end;

   declare
      --  A member numbered above 99_999: legal in an eight-digit field, and
      --  until 30 December 2026 it ended the run with CONSTRAINT_ERROR at
      --  the multiplication by 1000 in sources-line_stores.adb.
      Path : constant String := Compose (Work, "big.txt");
   begin
      Write_File ("big.txt",
                  Trailing ("A LINE FAR DOWN", "00100000") & ASCII.LF);
      declare
         S : constant Sources.Sequenced.Handle :=
           Sources.Sequenced.Open (Path, 73, 80);
      begin
         Check ("a member numbered above 99,999 is read, not refused",
                Sources.Image
                  (Sources.Sequence_Number_Of (Sources.Source'Class (S), 1)),
                "100000");
      end;
   end;

   begin
      Try_Number ("not a number");
      Failed_To_Raise ("text that is not a number is refused");
   exception
      when E : Sources.Not_A_Number =>
         Check_Said ("text that is not a number is refused",
                     Diagnostics.Text_Of (E), "not a number");
   end;

   ------------------------------------------------------------------
   --  The line's modification level: the two columns beside the
   --  number in a statistics-bearing standard field. It is the LINE's
   --  datum, read and kept, because a renumber that wrote digits over
   --  those columns would destroy what ISPF recorded.
   ------------------------------------------------------------------
   declare
      Path  : constant String := Compose (Work, "levels.txt");
      Where : constant Numbering.Field :=
        Numbering.Number_Field (Fixed, 80, With_Statistics => True);
      Level : constant Numbering.Field :=
        Numbering.Level_Field (Fixed, 80, With_Statistics => True);
   begin
      Write_File ("levels.txt",
                  Trailing ("FIRST LINE", "00040002") & ASCII.LF &
                  Trailing ("SECOND LINE", "00050000") & ASCII.LF &
                  Trailing ("THIRD LINE", "000600  ") & ASCII.LF);
      declare
         S : constant Sources.Sequenced.Handle :=
           Sources.Sequenced.Open (Path,
                                   Sources.Sequenced.Column (Where.First),
                                   Sources.Sequenced.Column (Where.Last),
                                   Level_Last => Level.Last);
         Which : Sources.Source'Class renames Sources.Source'Class (S);
      begin
         Check ("the number is the six digits",
                Sources.Image (Sources.Sequence_Number_Of (Which, 1)),
                "400");
         Check ("and the level is the two beside it",
                Sources.Image (Sources.Modification_Level_Of (Which, 1)),
                "02");

         --  00 IS a level, and the type says so: a recorded level and none
         --  recorded are two states of a union, not two values of one range.
         --  Until 30 December 2026 the absence was 100, a value inside the
         --  type that is not a level at all.
         Check ("a level of zero is a level",
                Sources.Image (Sources.Modification_Level_Of (Which, 2)),
                "00");
         Check ("told apart from none",
                Sources.Modification_Level_Of (Which, 2) = Sources.No_Level,
                False);
         Check ("because the one was recorded",
                Sources.Modification_Level_Of (Which, 2).Recorded, True);
         Check ("and it is level zero, which the type holds as a level",
                Sources.Image (Sources.Level_Of (0)), "00");
         Check ("while none recorded holds no level to read",
                Sources.No_Level.Recorded, False);

         --  Blanks where the level goes: none was recorded.
         Check ("a blank level field is no level",
                Sources.Image (Sources.Modification_Level_Of (Which, 3)),
                "none");

         --  The whole field comes out of the text, level included: what the
         --  line says is what the line says.
         Check ("the level is not in the line's text",
                Sources.Line_Text (Which, 1)'Length, 72);
         Check ("which is the whole field out of the record",
                Sources.Line_Text (Which, 1) (1 .. 10), "FIRST LINE");
      end;
   end;

   declare
      --  A variable-length record carries the field at the FRONT, so the
      --  level's two columns sit between the number and the text. Until the
      --  field was read whole, on 30 December 2026, they stayed in the text
      --  and were read as data.
      Path : constant String := Compose (Work, "front.txt");
   begin
      Write_File ("front.txt", "00040002THE TEXT ITSELF" & ASCII.LF);
      declare
         S : constant Sources.Sequenced.Handle :=
           Sources.Sequenced.Open (Path, 1, 6, Level_Last => 8);
         Which : Sources.Source'Class renames Sources.Source'Class (S);
      begin
         Check ("a field at the front gives its number",
                Sources.Image (Sources.Sequence_Number_Of (Which, 1)),
                "400");
         Check ("and its level",
                Sources.Image (Sources.Modification_Level_Of (Which, 1)),
                "02");
         Check ("and the level's columns are not left in the text",
                Sources.Line_Text (Which, 1), "THE TEXT ITSELF");
      end;
   end;

   declare
      --  A level field that is neither digits nor blank is refused, as a
      --  number field is: reading a wrong column range as data would be
      --  worse than declining.
      Path : constant String := Compose (Work, "badlevel.txt");

      procedure Try_Levels is
         S : constant Sources.Sequenced.Handle :=
           Sources.Sequenced.Open (Path, 73, 78, Level_Last => 80);
      begin
         raise Program_Error with Sources.Kind (Sources.Source'Class (S));
      end Try_Levels;
   begin
      Write_File ("badlevel.txt",
                  Trailing ("A LINE", "000400XY") & ASCII.LF);
      Try_Levels;
      Failed_To_Raise ("a level field that is not digits is refused");
   exception
      when E : Sources.Malformed =>
         declare
            Said : constant String := Diagnostics.Text_Of (E);
         begin
            Check_Said ("the refusal quotes the field", Said, "XY");
            Check_Said ("and names its columns", Said, "79");
            Check_Said ("and says what it is not",
                        Said, "modification level");
         end;
   end;

   --  A source whose numbering has no level field answers none for every
   --  line: WYLBUR keeps no level beside its numbers, and a standard field
   --  in a member with no statistics is eight digits of number.
   declare
      Path : constant String := Compose (Work, "nolevel.txt");
   begin
      Write_File ("nolevel.txt",
                  Trailing ("A LINE", "00000400") & ASCII.LF);
      declare
         S : constant Sources.Sequenced.Handle :=
           Sources.Sequenced.Open (Path, 73, 80);
         Which : Sources.Source'Class renames Sources.Source'Class (S);
      begin
         Check ("a field of digits alone gives the whole number",
                Sources.Image (Sources.Sequence_Number_Of (Which, 1)),
                "400");
         Check ("and no level at all",
                Sources.Image (Sources.Modification_Level_Of (Which, 1)),
                "none");
      end;
   end;

   ------------------------------------------------------------------
   --  The FORM a number is shown in belongs to the numbering, not to
   --  the number (Shmuel, 30 December 2026: "x,y is Wylbur; IPF uses
   --  integers"). One type holds both, in thousandths, so the number
   --  cannot say which it is and the source is asked.
   ------------------------------------------------------------------
   Check ("a whole number shows whole", Sources.Image (Sources.Whole (100)),
          "100");
   Check ("with no fraction on it", Sources.Image (Sources.Whole (1)), "1");
   Check ("a fractional one shows its thousandths",
          Sources.Image (Sources.Fraction (100_500)), "100.500");
   Check ("zeroes and all", Sources.Image (Sources.Fraction (1_000)),
          "1.000");

   declare
      Path : constant String := Compose (Work, "form.txt");
   begin
      Write_File ("form.txt",
                  Trailing ("A LINE", "00000100") & ASCII.LF &
                  "SHORT" & ASCII.LF);
      declare
         S : constant Sources.Sequenced.Handle :=
           Sources.Sequenced.Open (Path, 73, 80);
         Which : Sources.Source'Class renames Sources.Source'Class (S);
      begin
         Check ("a sequenced stream's numbers are whole",
                Sources.Scheme'Image
                  (Sources.Sequence_Number_Of (Which, 1).Of_Scheme),
                Sources.Scheme'Image (Sources.Whole_Lines));
         Check ("so it shows them whole", Sources.Shown (Which, 1), "100");
         Check ("and a line with none as dots of that width",
                Sources.Shown (Which, 2), "......");
         Check ("which is six, not WYLBUR's eight",
                Sources.Shown (Which, 2)'Length, 6);
      end;
   end;

   Set_Exit_Status (if Any_Failed then 1 else 0);
end T_Numbering;
