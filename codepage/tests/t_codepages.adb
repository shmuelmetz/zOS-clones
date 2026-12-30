--  t_codepages.adb -- the shared code page service: what the shipped tables
--  say, that an undefined octet is reported and not substituted, that a
--  round trip is octet for octet, and that a table which is not there is an
--  error naming the page. It calls Code_Pages rather than running cpconv and
--  parsing its report (framework.md section 8, rule 13).
--
--  The two rules of framework.md section 2 are what nearly every assertion
--  here is about: never guess silently, and write an unchanged file back
--  octet for octet.
--
--  What stays in tests/codepage/t-codepages.rex is cpconv's own interface,
--  which is a command a user runs: its arguments, its exit status, and the
--  file it writes.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Command_Line;  use Ada.Command_Line;
with Checks;            use Checks;
with Code_Pages;        use Code_Pages;
with Diagnostics;

procedure T_Codepages is

   Tables : constant String := "codepage/tables";

   --  In how many of the 256 octets two pages differ, and whether a given
   --  code point is one of the differences.
   procedure Compare (First, Second : Page_Access;
                      Differences   : out Natural;
                      Holds         : Code_Point;
                      Found         : out Boolean) is
   begin
      Differences := 0;
      Found := False;
      for B in Octet'Range loop
         if To_Code_Point (First.all, B) /= To_Code_Point (Second.all, B) then
            Differences := Differences + 1;
            if To_Code_Point (Second.all, B) = Holds then
               Found := True;
            end if;
         end if;
      end loop;
   end Compare;

   function Undefined_In (Of_Page : Page_Access) return Natural is
      Count : Natural := 0;
   begin
      for B in Octet'Range loop
         if Is_Undefined (Of_Page.all, B) then
            Count := Count + 1;
         end if;
      end loop;
      return Count;
   end Undefined_In;

begin
   --  Latin-1 and Latin-9 differ in exactly eight positions, the euro among
   --  them (framework.md section 2).
   declare
      One   : constant Page_Access := Load ("8859-1", Tables);
      Nine  : constant Page_Access := Load ("8859-15", Tables);
      Count : Natural;
      Euro  : Boolean;
   begin
      Compare (One, Nine, Count, Holds => 16#20AC#, Found => Euro);
      Check ("Latin-1 and Latin-9 differ in eight positions", Count, 8);
      Check ("the euro is one of them", Euro, True);
      Check ("the euro sits at A4 in Latin-9",
             Natural (To_Code_Point (Nine.all, 16#A4#)), 16#20AC#);
      Check ("A4 is the currency sign in Latin-1",
             Natural (To_Code_Point (One.all, 16#A4#)), 16#00A4#);
      Check ("a page carries its own name", Name (Nine.all), "8859-15");
   end;

   --  A page with undefined octets reports them as undefined, and never as a
   --  substitute character.
   declare
      Hebrew : constant Page_Access := Load ("8859-8", Tables);
   begin
      Check ("ISO 8859-8 leaves 36 octets undefined",
             Undefined_In (Hebrew), 36);
      --  No_Code_Point is outside Natural on purpose: it is a code point no
      --  character has, so it is compared as one.
      Check ("an undefined octet answers with no code point, not U+FFFD",
             To_Code_Point (Hebrew.all, 16#A1#) = No_Code_Point, True);
      Check ("and it is not U+FFFD, which would be a substitution",
             To_Code_Point (Hebrew.all, 16#A1#) = 16#FFFD#, False);
      Check ("and a defined one answers with its character",
             Natural (To_Code_Point (Hebrew.all, 16#E0#)), 16#05D0#);
   end;

   --  Every octet through EBCDIC 037 to Latin-1 and back comes out as
   --  itself: section 2's rule that an unchanged file is written back octet
   --  for octet, including octets the page does not define. The old suite
   --  wrote a 256-octet file, converted it twice and compared the hex; here
   --  the round trip is the two maps, with no file in it at all.
   declare
      P037   : constant Page_Access := Load ("037", Tables);
      Latin  : constant Page_Access := Load ("8859-1", Tables);
      Intact : Natural := 0;
      Kept   : Natural := 0;
   begin
      for B in Octet'Range loop
         declare
            Point : constant Code_Point := To_Code_Point (P037.all, B);
         begin
            if Point = No_Code_Point then
               --  Undefined in the source page: the octet is carried as
               --  itself, which is what the caller does with it.
               Kept := Kept + 1;
               Intact := Intact + 1;
            elsif Is_Represented (Latin.all, Point)
              and then To_Code_Point
                         (P037.all, To_Octet (P037.all, Point)) = Point
            then
               Intact := Intact + 1;
            end if;
         end;
      end loop;
      Check ("all 256 octets round trip through 037 and Latin-1", Intact, 256);
      Check ("and 037 defines every one of them, so none is carried as itself",
             Kept, 0);
   end;

   --  EBCDIC 037 and 1047 differ in six positions, and the brackets are why
   --  section 2 says the wrong choice damages source code with no error
   --  message. The 1047 table comes from ICU's ibm-1047_P100-1995, made by
   --  IBM from 34B00417.RPMAP100.
   declare
      P037    : constant Page_Access := Load ("037", Tables);
      P1047   : constant Page_Access := Load ("1047", Tables);
      Count   : Natural;
      Ignored : Boolean;
   begin
      Compare (P037, P1047, Count, Holds => 0, Found => Ignored);
      Check ("037 and 1047 differ in six positions", Count, 6);
      Check ("left bracket is BA in 037",
             Natural (To_Octet (P037.all, 16#005B#)), 16#BA#);
      Check ("left bracket is AD in 1047",
             Natural (To_Octet (P1047.all, 16#005B#)), 16#AD#);
      Check ("right bracket is BB in 037",
             Natural (To_Octet (P037.all, 16#005D#)), 16#BB#);
      Check ("right bracket is BD in 1047",
             Natural (To_Octet (P1047.all, 16#005D#)), 16#BD#);
      Check ("AD is eth in 037, not a bracket",
             Natural (To_Code_Point (P037.all, 16#AD#)), 16#00DD#);
   end;

   --  A table that is not there is an error naming the page and the file it
   --  was looked for in, never a silent default.
   declare
      Missing : Page_Access;
   begin
      Missing := Load ("9999", Tables);
      Failed_To_Raise ("a table that is not there is refused");
   exception
      when E : Not_Found =>
         declare
            Said : constant String := Diagnostics.Text_Of (E);
         begin
            Check_Said ("a table that is not there is refused", Said, "9999");
            Check_Said ("and the refusal names the file looked for",
                        Said, "codepage/tables");
         end;
   end;

   --  A code point the page cannot hold stops the caller rather than being
   --  substituted: the euro has no octet in Latin-1.
   declare
      One : constant Page_Access := Load ("8859-1", Tables);
      B   : Octet;
   begin
      Check ("the euro is not in Latin-1",
             Is_Represented (One.all, 16#20AC#), False);
      B := To_Octet (One.all, 16#20AC#);
      Failed_To_Raise ("and asking for its octet is refused");
   exception
      when E : Not_Represented =>
         Check_Said ("and asking for its octet is refused",
                     Diagnostics.Text_Of (E), "20AC");
   end;

   Set_Exit_Status (if Any_Failed then 1 else 0);
end T_Codepages;
