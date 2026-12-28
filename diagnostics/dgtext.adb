--  dgtext -- the diagnostics service's own main, so that the service can be
--  tested the way the other shared services are (tests/diagnostics).
--
--  WHAT IT DOES. It raises one diagnostic through Diagnostics.Fail, catches
--  it, and prints how many octets the exception message holds, how many the
--  whole text holds, how many characters the message decodes to, and whether
--  it is still well-formed UTF-8. A test can then check that a message cut
--  at the limit was cut between characters and not through one.
--
--  The text is built here from a kind and a count -- ascii, hebrew (two
--  octets a letter) or han (three) -- and not taken as octets on the command
--  line, because a command line does not carry UTF-8 intact on every system:
--  ooRexx hands the string to the shell, and Windows converts it by the
--  machine's ANSI code page, which doubled every octet when this was first
--  tried. The one text an argument may carry is ASCII, for the plain case.
--
--  WHY IT IS NEEDED. Member names may hold any Unicode letter or digit, so a
--  diagnostic can carry Hebrew, Greek or Cyrillic, and the limit counts
--  octets. Nothing else in the repository reads Exception_Message, so
--  without this program the cut is never exercised by a test.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 28 December 2026,
--  for Seymour J. Metz (H: Shmuel שמואל בן לייביש ולאה).

with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with Ada.Text_IO;
with Diagnostics;

procedure Dgtext is

   package CLI renames Ada.Command_Line;
   package IO renames Ada.Text_IO;
   package UTF renames Ada.Strings.UTF_Encoding;

   Raised_For_The_Test : exception;

   procedure Usage is
   begin
      IO.Put_Line (IO.Standard_Error, "dgtext ascii|hebrew|han <count>");
      IO.Put_Line (IO.Standard_Error, "dgtext text <ASCII text>");
      IO.Put_Line
        (IO.Standard_Error,
         "  raises one diagnostic carrying that text and reports what the "
         & "exception message kept");
      CLI.Set_Exit_Status (2);
   end Usage;

   --  One character repeated Count times, encoded as UTF-8 here so that no
   --  shell or code page stands between the text and the service.
   function Repeated (Of_Character : Wide_Wide_Character; Count : Natural)
     return String
   is (UTF.Wide_Wide_Strings.Encode
         (Wide_Wide_String'(1 .. Count => Of_Character)));

   Hebrew_Shin : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#05E9#);
   Han_Character : constant Wide_Wide_Character := Wide_Wide_Character'Val (16#6F22#);

begin
   if CLI.Argument_Count /= 2 then
      Usage;
      return;
   end if;

   declare
      Kind : constant String := CLI.Argument (1);
      Text : constant String :=
        (if Kind = "text" then CLI.Argument (2)
         elsif Kind = "ascii" then
           String'(1 .. Natural'Value (CLI.Argument (2)) => 'x')
         elsif Kind = "hebrew" then
           Repeated (Hebrew_Shin, Natural'Value (CLI.Argument (2)))
         elsif Kind = "han" then
           Repeated (Han_Character, Natural'Value (CLI.Argument (2)))
         else "");
   begin
      if Text = "" and then Kind /= "text" then
         Usage;
         return;
      end if;

      Diagnostics.Fail (Raised_For_The_Test'Identity, Text);
   exception
      when Caught : others =>
         declare
            Message : constant String :=
              Ada.Exceptions.Exception_Message (Caught);
            Whole : constant String := Diagnostics.Text_Of (Caught);
         begin
            IO.Put_Line ("message-octets" & Message'Length'Image);
            IO.Put_Line ("whole-octets" & Whole'Length'Image);

            --  Decoding is the test: a message cut through a UTF-8 sequence
            --  raises Encoding_Error here, which is exactly what a handler
            --  displaying the message would suffer.
            declare
               Characters : constant Wide_Wide_String :=
                 UTF.Wide_Wide_Strings.Decode (Message);
            begin
               IO.Put_Line
                 ("message-characters" & Characters'Length'Image);
               IO.Put_Line ("message-utf8 well-formed");
            end;
         exception
            when UTF.Encoding_Error =>
               IO.Put_Line ("message-utf8 malformed: cut through a character");
               CLI.Set_Exit_Status (1);
         end;
   end;
end Dgtext;
