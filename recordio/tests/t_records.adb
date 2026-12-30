--  t_records.adb -- the shared record I/O service: what a format means, what
--  a record is and is not, and what is refused rather than guessed. It calls
--  Record_IO rather than driving recio and reading its report back
--  (framework.md section 8, rule 13).
--
--  The service's own rules are what these assertions are about. A record is
--  the octets of the record: a variable record's descriptor word describes it
--  and is not part of it. Nothing is guessed: a format that needs a record
--  length and is given none is refused, and so are octets that do not divide
--  into whole records. Nothing is substituted: an octet the code page leaves
--  undefined stops the conversion and is named.
--
--  What stays in tests/recordio/t-records.rex is recio's own interface: a
--  file read as records and printed, the hex it prints where no code page is
--  given, and the file --build writes.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Command_Line;  use Ada.Command_Line;
with Checks;            use Checks;
with Code_Pages;
with Record_IO;         use Record_IO;
with Diagnostics;

procedure T_Records is

   Tables : constant String := "codepage/tables";

   Ebcdic : constant Code_Pages.Page_Access :=
     Code_Pages.Load ("037", Tables);
   Latin  : constant Code_Pages.Page_Access :=
     Code_Pages.Load ("8859-1", Tables);
   Hebrew : constant Code_Pages.Page_Access :=
     Code_Pages.Load ("8859-8", Tables);

   --  Text as the octets of a page, which is how a caller makes a record.
   function As (P : Code_Pages.Page_Access; Text : String) return Octets is
     (Octets_Of (P, Text));

   --  Octet is Code_Pages.Octet, whose operators this unit does not see
   --  without a use type clause for it; the arithmetic is done in Natural.
   function Hex (Of_Octet : Octet) return String is
      Digits_Of : constant String := "0123456789ABCDEF";
      Value     : constant Natural := Natural (Of_Octet);
   begin
      return Digits_Of (Value / 16 + 1) & Digits_Of (Value mod 16 + 1);
   end Hex;

   --  Each of these raises from a statement. An exception raised while
   --  elaborating a block's declarations propagates to the ENCLOSING block,
   --  past the handler written on the block itself, so a test that opens a
   --  bad member in a declaration never reaches its own "exception" part --
   --  which is how the first run of this program ended with the run-time
   --  printing RECORD_IO.NO_SUCH_RECORD instead of reporting an assertion.
   procedure Try_Open (Data : Octets; F : Format; Length : Natural) is
      R : constant Reader := Open (Data, F, Length);
      pragma Unreferenced (R);
   begin
      --  Not reached: the Open above is what raises.
      raise Program_Error with "Open returned for" & Format'Image (F);
   end Try_Open;

   procedure Try_Record (R : Reader; Index : Positive) is
      Octets_Of_It : constant Octets := Record_Octets (R, Index);
      pragma Unreferenced (Octets_Of_It);
   begin
      raise Program_Error with "record returned";
   end Try_Record;

   procedure Try_Build (Items : Octets; Sizes : Lengths;
                        F : Format; Length : Natural; Pad : Octet) is
      Built : constant Octets := Build (Items, Sizes, F, Length, Pad);
      pragma Unreferenced (Built);
   begin
      raise Program_Error with "build returned";
   end Try_Build;

   procedure Try_Text (P : Code_Pages.Page_Access; Data : Octets) is
      Said : constant String := Text (P, Data);
      pragma Unreferenced (Said);
   begin
      raise Program_Error with "text returned";
   end Try_Text;

   procedure Try_Octets (P : Code_Pages.Page_Access; Of_Text : String) is
      Data : constant Octets := Octets_Of (P, Of_Text);
      pragma Unreferenced (Data);
   begin
      raise Program_Error with "octets returned";
   end Try_Octets;

begin
   ------------------------------------------------------------------
   --  Fixed records: every one is the record length, padded with the
   --  page's own space, and read back whole.
   ------------------------------------------------------------------
   declare
      First  : constant Octets := As (Ebcdic, "FIRST RECORD");
      Second : constant Octets := As (Ebcdic, "SECOND RECORD");
      Member : constant Octets :=
        Build (Items  => First & Second,
               Sizes  => [First'Length, Second'Length],
               F      => Fixed,
               Length => 80,
               Pad    => Space_In (Ebcdic));
      R : constant Reader := Open (Member, Fixed, 80);
   begin
      Check ("a fixed member is its records, end to end",
             Member'Length, 160);
      Check ("and reads back as the same count", Count (R), 2);
      Check ("the first record keeps its text",
             Text (Ebcdic, Record_Octets (R, 1)) (1 .. 12), "FIRST RECORD");
      Check ("and is the full record length", Record_Length (R, 1), 80);
      Check ("the second likewise",
             Text (Ebcdic, Record_Octets (R, 2)) (1 .. 13), "SECOND RECORD");

      --  The padding is the page's space and not a blank from the code: in
      --  EBCDIC 037 that is X'40', which is why Space_In exists at all.
      Check ("the padding is the page's own space, X'40'",
             Hex (Record_Octets (R, 1) (13)), "40");
      Check ("and the space came from the page, not from the code",
             Hex (Space_In (Ebcdic)), "40");
      Check ("which is a different octet in Latin-1",
             Hex (Space_In (Latin)), "20");

      --  A record this reader has not got is refused, naming the index: a
      --  caller asking for record 3 of 2 has a bug, and a service that
      --  answered with blanks would hide it.
      begin
         Try_Record (R, 3);
         Failed_To_Raise ("asking for a record that is not there is refused");
      exception
         when E : No_Such_Record =>
            Check_Said ("asking for a record that is not there is refused",
                        Diagnostics.Text_Of (E), "3");
      end;
   end;

   ------------------------------------------------------------------
   --  Variable records: each carries a four-octet descriptor, which
   --  describes the record and is not part of it.
   ------------------------------------------------------------------
   declare
      First  : constant Octets := As (Ebcdic, "FIRST RECORD");
      Second : constant Octets := As (Ebcdic, "SECOND RECORD");
      Member : constant Octets :=
        Build (Items  => First & Second,
               Sizes  => [First'Length, Second'Length],
               F      => Variable,
               Length => 80,
               Pad    => Space_In (Ebcdic));
      R : constant Reader := Open (Member, Variable, 80);
   begin
      Check ("variable records read back", Count (R), 2);
      Check ("a variable record is as long as its text",
             Record_Length (R, 1), 12);
      Check ("the next one its own length", Record_Length (R, 2), 13);
      Check ("and the text has no descriptor in it",
             Text (Ebcdic, Record_Octets (R, 1)), "FIRST RECORD");
      Check ("while the member carries the descriptors",
             Member'Length, 12 + 13 + 8);
      Check ("whose first two octets are the record's whole length",
             Natural (Member (1)) * 256 + Natural (Member (2)), 16);
   end;

   ------------------------------------------------------------------
   --  Undefined: no record structure, so the member is one record.
   ------------------------------------------------------------------
   declare
      Member : constant Octets := [1 .. 160 => Space_In (Ebcdic)];
      R      : constant Reader := Open (Member, Undefined, 0);
   begin
      Check ("an undefined member is one record", Count (R), 1);
      Check ("and that record is the whole member", Record_Length (R, 1), 160);
      Check ("a record length is not needed for it", Length_Of (R), 0);
   end;

   ------------------------------------------------------------------
   --  What is refused rather than guessed.
   ------------------------------------------------------------------
   declare
      Member : constant Octets := [1 .. 80 => 0];
   begin
      Try_Open (Member, Fixed, 0);
      Failed_To_Raise ("a fixed read with no record length is refused");
   exception
      when E : No_Length =>
         declare
            Said : constant String := Diagnostics.Text_Of (E);
         begin
            Check_Said ("a fixed read with no record length is refused",
                        Said, "no record length is recorded");
            Check_Said ("and the refusal says what a fixed member is",
                        Said, "as long as its record length");
         end;
   end;

   declare
      --  90 octets of an 80-octet record: the member does not divide, and
      --  the last 10 are either a short record or the wrong length written
      --  somewhere. Either way it is reported, not silently dropped.
      Member : constant Octets := [1 .. 90 => 0];
   begin
      Try_Open (Member, Fixed, 80);
      Failed_To_Raise ("a member that does not divide into records is refused");
   exception
      when E : Short_Record =>
         declare
            Said : constant String := Diagnostics.Text_Of (E);
         begin
            Check_Said ("a member that does not divide into records is refused",
                        Said, "90");
            Check_Said ("and the refusal agrees in number", Said, "80");
         end;
   end;

   declare
      Long : constant Octets := As (Ebcdic, "this record is far too long");
   begin
      Try_Build (Items  => Long,
                 Sizes  => [Long'Length],
                 F      => Fixed,
                 Length => 10,
                 Pad    => Space_In (Ebcdic));
      Failed_To_Raise ("a record too long for the record length is refused");
   exception
      when E : Too_Long =>
         declare
            Said : constant String := Diagnostics.Text_Of (E);
         begin
            Check_Said ("a record too long for the record length is refused",
                        Said, "27");
            Check_Said ("and the refusal names the record length", Said, "10");
         end;
   end;

   ------------------------------------------------------------------
   --  Text, through the code page service and only through it.
   ------------------------------------------------------------------
   declare
      --  X'A1' is undefined in ISO 8859-8 (the Ada code page suite counts
      --  36 such octets). It is reported with its position, and nothing is
      --  put in its place.
      Data : constant Octets := [16#41#, 16#A1#, 16#42#];
   begin
      Check ("the service can be asked before it is told",
             First_Undefined (Hebrew, Data), 2);
      Try_Text (Hebrew, Data);
      Failed_To_Raise ("an undefined octet is refused, not replaced");
   exception
      when E : Undefined_Octet =>
         declare
            Said : constant String := Diagnostics.Text_Of (E);
         begin
            Check_Said ("an undefined octet is refused, not replaced",
                        Said, "A1");
            Check_Said ("and the refusal says where in the record it is",
                        Said, "2");
            Check ("and nothing is substituted for it",
                   (for all C of Said => C /= Character'Val (16#FD#)), True);
         end;
   end;

   declare
      --  The euro has no octet in Latin-1: a character the page cannot hold
      --  stops the caller rather than being transliterated to "EUR" or
      --  dropped.
      Euro : constant String :=
        Character'Val (16#E2#) & Character'Val (16#82#)
        & Character'Val (16#AC#);
   begin
      Try_Octets (Latin, Euro);
      Failed_To_Raise ("a character the page cannot hold is refused");
   exception
      when E : Code_Pages.Not_Represented =>
         Check_Said ("a character the page cannot hold is refused",
                     Diagnostics.Text_Of (E), "20AC");
   end;

   --  A round trip through a page: text to octets and back is the same text.
   declare
      Said : constant String := "THE QUICK BROWN FOX";
   begin
      Check ("text through a page and back is the same text",
             Text (Ebcdic, Octets_Of (Ebcdic, Said)), Said);
   end;

   Set_Exit_Status (if Any_Failed then 1 else 0);
end T_Records;
