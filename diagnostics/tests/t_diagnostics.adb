--  t_diagnostics.adb -- the diagnostics service: the whole text is kept, and
--  the exception message is cut between characters, never through one. It
--  calls Fail and Text_Of rather than running a command and reading its
--  report back (framework.md section 8, rule 13).
--
--  This suite is the reason the rule's first example reads as it does. It
--  used to drive dgtext, a command written for no purpose but to raise one
--  diagnostic and print four numbers about it; the text had to be built
--  inside that command, from a kind and a count, because a command line does
--  not carry UTF-8 intact -- Windows converts it by the console code page,
--  which doubled every octet when the suite was first written. Here the text
--  is a string in the program that raises it, and the question "how many
--  octets does the message hold" is asked of the service directly.
--
--  Member names may hold any Unicode letter or digit (member_names.ads), so
--  a diagnostic can carry Hebrew, Greek, Cyrillic or Han, and the limit
--  counts octets. Nothing else in the repository reads Exception_Message, so
--  without this suite the cut is never exercised.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Command_Line;  use Ada.Command_Line;
with Ada.Exceptions;    use Ada.Exceptions;
with Interfaces;        use Interfaces;
with Checks;            use Checks;
with Diagnostics;

procedure T_Diagnostics is

   Limit : constant := Diagnostics.Message_Limit;

   Some_Error : exception;

   --  One letter of each width in UTF-8, as the octets a source file holds.
   Aleph : constant String := Character'Val (16#D7#) & Character'Val (16#90#);
   Han   : constant String :=
     Character'Val (16#E6#) & Character'Val (16#BC#) & Character'Val (16#A2#);

   function Repeated (This : String; Times : Natural) return String is
      Result : String (1 .. This'Length * Times);
   begin
      for I in 1 .. Times loop
         Result (This'Length * (I - 1) + 1 .. This'Length * I) := This;
      end loop;
      return Result;
   end Repeated;

   --  How many characters a run of UTF-8 decodes to, counted from the
   --  leading octets: a continuation octet is 10xxxxxx and starts nothing.
   function Characters_In (Text : String) return Natural is
      Count : Natural := 0;
   begin
      for C of Text loop
         if (Unsigned_8 (Character'Pos (C)) and 2#1100_0000#)
              /= 2#1000_0000#
         then
            Count := Count + 1;
         end if;
      end loop;
      return Count;
   end Characters_In;

   --  Whether a run of UTF-8 is well-formed: every leading octet is followed
   --  by as many continuation octets as its own bits promise. A message cut
   --  through a character would fail this, which is the point: octets that
   --  are not UTF-8 make a console print a replacement character and can
   --  make a log pipeline drop the line altogether.
   function Well_Formed (Text : String) return Boolean is
      I : Natural := Text'First;
   begin
      while I <= Text'Last loop
         declare
            Lead   : constant Natural := Character'Pos (Text (I));
            Follow : Natural;
         begin
            if Lead < 16#80# then
               Follow := 0;
            elsif Lead < 16#C0# then
               return False;       --  a continuation octet leading
            elsif Lead < 16#E0# then
               Follow := 1;
            elsif Lead < 16#F0# then
               Follow := 2;
            elsif Lead < 16#F8# then
               Follow := 3;
            else
               return False;
            end if;
            if I + Follow > Text'Last then
               return False;
            end if;
            for J in I + 1 .. I + Follow loop
               if (Unsigned_8 (Character'Pos (Text (J))) and 2#1100_0000#)
                    /= 2#1000_0000#
               then
                  return False;
               end if;
            end loop;
            I := I + Follow + 1;
         end;
      end loop;
      return True;
   end Well_Formed;

   --  Raise Text through Fail and answer with what a handler sees.
   procedure Raised (Text         : String;
                     Message      : out String;
                     Last         : out Natural;
                     Whole_Length : out Natural) is
   begin
      Diagnostics.Fail (Some_Error'Identity, Text);
   exception
      when E : Some_Error =>
         declare
            Said : constant String := Exception_Message (E);
         begin
            Last := Said'Length;
            Message (Message'First .. Message'First + Said'Length - 1) := Said;
            Whole_Length := Diagnostics.Text_Of (E)'Length;
         end;
   end Raised;

   Buffer : String (1 .. 4096);
   Length : Natural;
   Whole  : Natural;

begin
   --  A short diagnostic reaches the message unharmed.
   declare
      Text : constant String :=
        "BLKSIZE=7000 is not a multiple of LRECL=80";
   begin
      Raised (Text, Buffer, Length, Whole);
      Check ("a short message is not cut", Length, Text'Length);
      Check ("and the whole text is the same length", Whole, Text'Length);
      Check ("and it is well-formed",
             Well_Formed (Buffer (1 .. Length)), True);
   end;

   --  A long ASCII diagnostic is cut at the limit exactly: no ASCII
   --  character spans two octets, so nothing has to be given back.
   declare
      Text : constant String := Repeated ("a", 500);
   begin
      Raised (Text, Buffer, Length, Whole);
      Check ("a long ASCII message is cut at the limit", Length, Limit);
      Check ("and every octet is a character",
             Characters_In (Buffer (1 .. Length)), Limit);
      Check ("and the whole text keeps all of it", Whole, 500);
      Check ("and it is well-formed",
             Well_Formed (Buffer (1 .. Length)), True);
   end;

   --  Two octets to the letter: the hundredth aleph ends exactly at the
   --  limit, so it is whole and is kept, and the message is the full 200
   --  octets of 100 letters.
   declare
      Text : constant String := Repeated (Aleph, 150);
   begin
      Raised (Text, Buffer, Length, Whole);
      Check ("a Hebrew message keeps the letter that ends at the limit",
             Length, Limit);
      Check ("and it holds whole letters only",
             Characters_In (Buffer (1 .. Length)), Limit / 2);
      Check ("and it is well-formed UTF-8",
             Well_Formed (Buffer (1 .. Length)), True);
      Check ("and the whole text keeps every letter", Whole, 300);
   end;

   --  Three octets to the character: 66 fit in 198 octets and the 67th would
   --  end at 201, so it is given back entire and the message is short of the
   --  limit. This is the cut that would have fallen through a character.
   declare
      Text : constant String := Repeated (Han, 100);
   begin
      Raised (Text, Buffer, Length, Whole);
      Check ("a three-octet message stops at the last whole character",
             Length, 198);
      Check ("and it holds whole characters only",
             Characters_In (Buffer (1 .. Length)), 66);
      Check ("and it is well-formed UTF-8",
             Well_Formed (Buffer (1 .. Length)), True);
      Check ("and the whole text keeps every character", Whole, 300);
   end;

   --  An occurrence this service did not raise is answered with its own
   --  message, which nothing cut, and not with the text of the last Fail.
   begin
      raise Some_Error with "raised by a caller, not through Fail";
   exception
      when E : Some_Error =>
         Check ("an exception not raised through Fail keeps its own message",
                Diagnostics.Text_Of (E),
                "raised by a caller, not through Fail");
   end;

   --  And one occurrence may be read as often as a handler needs to
   --  (diagnostics.ads on Clear, changed 30 December 2026).
   declare
      Text : constant String := Repeated ("b", 400);
   begin
      Diagnostics.Fail (Some_Error'Identity, Text);
   exception
      when E : Some_Error =>
         Check ("the whole text is there on the first read",
                Diagnostics.Text_Of (E)'Length, 400);
         Check ("and on the second", Diagnostics.Text_Of (E)'Length, 400);
         Check ("and Whole_Text_Of_Last_Diagnostic agrees",
                Diagnostics.Whole_Text_Of_Last_Diagnostic'Length, 400);
         Diagnostics.Clear;
         Check ("until Clear, which is what empties it",
                Diagnostics.Whole_Text_Of_Last_Diagnostic'Length, 0);
   end;

   Set_Exit_Status (if Any_Failed then 1 else 0);
end T_Diagnostics;
