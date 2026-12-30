--  msgcheck.adb -- a driver for Dcf_Messages, so that what the formatter
--  will do to the log can be tested before the formatter exists.
--
--  It is not a user's command and is not documented as one: it exists because
--  the rules of script-command.md section 6 -- a message reported once
--  however many passes meet it, severity deciding what continue= may do, the
--  counts, the exit status -- are rules about a sequence of reports, and a
--  test must be able to make that sequence.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 29 December 2026.

with Ada.Command_Line;  use Ada.Command_Line;
with Ada.Text_IO;       use Ada.Text_IO;
with Ada.Strings.Unbounded;  use Ada.Strings.Unbounded;
with Dcf_Messages;      use Dcf_Messages;

procedure Msgcheck is

   Said : Log;

   procedure Summarise (Continue : Boolean) is
   begin
      for Of_Severity in Severity loop
         Put_Line (Of_Severity'Image & " "
                   & Dcf_Messages.Count (Said, Of_Severity)'Image);
      end loop;
      Put_Line ("highest " & Highest (Said)'Image);
      Put_Line ("may continue "
                & (if May_Continue (Said, Continue) then "yes" else "no"));
      --  Both, because the status distinguishes "formatted, with errors"
      --  from "not formatted" and a test must see the pair (section 7).
      Put_Line ("exit written"
                & Dcf_Messages.Exit_Status (Said, Written => True)'Image);
      Put_Line ("exit unwritten"
                & Dcf_Messages.Exit_Status (Said, Written => False)'Image);
      Put_Line ("lines" & Line_Count (Said)'Image);
   end Summarise;

   Primary : constant String := "book.script";
   Chapter : constant String := "chapter1.script";

begin
   if Argument_Count = 0 then
      Put_Line ("msgcheck <case>: passes, severities, continue, chain,"
                & " appended, identifier");
      Set_Exit_Status (2);
      return;
   end if;

   if Argument (1) = "identifier" then
      --  Every message has one and it is printed; the original's ID is a
      --  parameter because a 3270 line is 80 columns wide and ours is not.
      Put_Line (Identifier (1, Warning) & " " & Identifier (42, Error)
                & " " & Identifier (7, Severe) & " "
                & Identifier (1234, Terminal));
      return;
   end if;

   Open (Said, Collecting);

   if Argument (1) = "passes" then
      --  The same message met on three passes: reported once, since the
      --  passes read the document from the start each time and reporting it
      --  three times would say it happened three times.
      for Pass in 1 .. 3 loop
         Report (Said, 11, Warning, "a tag was closed by the end of the file",
                 Source => Primary, Line => 40, Pass => Pass);
      end loop;
      --  Same identifier, different line: a different message.
      Report (Said, 11, Warning, "a tag was closed by the end of the file",
              Source => Primary, Line => 91, Pass => 1);
      Summarise (Continue => False);

   elsif Argument (1) = "severities" then
      Report (Said, 12, Warning, "an odd document", Source => Primary);
      Report (Said, 13, Error, "the output is not what was asked for",
              Source => Primary);
      Summarise (Continue => False);

   elsif Argument (1) = "continue" then
      --  Error is the one severity continue= decides.
      Report (Said, 13, Error, "the output is not what was asked for",
              Source => Primary);
      Summarise (Continue => True);

   elsif Argument (1) = "severe" then
      --  Severe and terminal stop either way.
      Report (Said, 14, Severe, "the formatter cannot do what was asked",
              Source => Primary);
      Summarise (Continue => True);

   elsif Argument (1) = "chain" then
      --  The imbed chain, printed when the failing source is not the primary
      --  input, with what was open at that line and the line as written.
      Report (Said, 15, Error, "a control word that is not a control word",
              Source         => Chapter,
              Line           => 12,
              Column         => 3,
              Imbedded_By    => [1 => To_Unbounded_String (Primary)],
              Open_Construct => ".dl at line 9",
              As_Written     => ".xy 3");
      Put_Line (Line_At (Said, 1));

   elsif Argument (1) = "primary" then
      --  No chain where the failing source is the primary input: the
      --  original gives TRACE when it tells the user something.
      Report (Said, 15, Error, "a control word that is not a control word",
              Source => Primary, Line => 12);
      Put_Line (Line_At (Said, 1));

   else
      Put_Line ("msgcheck: " & Argument (1) & " is not a case");
      Set_Exit_Status (2);
      return;
   end if;

   Close (Said);
end Msgcheck;
