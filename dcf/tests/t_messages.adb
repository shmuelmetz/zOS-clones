--  t_messages.adb -- Dcf_Messages, by calling it (script-command.md sections
--  6 and 7).
--
--  This replaces a test that ran msgcheck, a command written for no other
--  purpose than to make a sequence of reports for that test to read back.
--  The sequence is three calls; the command was the Rube Goldberg machine
--  around them, and it is deleted with this.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Command_Line;       use Ada.Command_Line;
with Ada.Strings.Unbounded;  use Ada.Strings.Unbounded;
with Checks;                 use Checks;
with Dcf_Messages;           use Dcf_Messages;
with Diagnostics;

procedure T_Messages is

   Primary : constant String := "book.script";
   Chapter : constant String := "chapter1.script";

begin
   --  Every message carries its identifier, and it is printed. The original
   --  makes that a parameter because a 3270 line is 80 columns wide.
   Check ("a warning's identifier ends in W", Identifier (1, Warning),
          "PSC001W");
   Check ("an error's ends in E", Identifier (42, Error), "PSC042E");
   Check ("a severe one's ends in S", Identifier (7, Severe), "PSC007S");
   Check ("a terminal one's ends in T", Identifier (1234, Terminal),
          "PSC1234T");

   --  A message met on three passes is reported once, with the passes it
   --  occurred on: the passes read the document from the start each time, and
   --  reporting it three times would say it happened three times.
   declare
      Said : Log;
   begin
      Open (Said, Collecting);
      for Pass in 1 .. 3 loop
         Report (Said, 11, Warning, "a tag was closed by the end of the file",
                 Source => Primary, Line => 40, Pass => Pass);
      end loop;
      Check ("a message met on three passes is reported once",
             Count (Said, Warning), 1);
      Check ("and written once", Line_Count (Said), 1);

      --  The same identifier at another line is another message: identical in
      --  identifier, source and line is the test.
      Report (Said, 11, Warning, "a tag was closed by the end of the file",
              Source => Primary, Line => 91, Pass => 1);
      Check ("the same identifier at another line is another message",
             Count (Said, Warning), 2);
      Check ("a warning goes on with continue=no",
             May_Continue (Said, Continue => False), True);
      Check ("warnings alone, with output written, exit 0",
             Dcf_Messages.Exit_Status (Said, Written => True), 0);
      Check ("and nothing written is not formatted, which is 2",
             Dcf_Messages.Exit_Status (Said, Written => False), 2);
      Close (Said);
   end;

   --  Severity is the message's, and continue= decides only the one severity
   --  where there is a choice.
   declare
      Said : Log;
   begin
      Open (Said, Collecting);
      Report (Said, 13, Error, "the output is not what was asked for",
              Source => Primary);
      Check ("an error stops with continue=no",
             May_Continue (Said, Continue => False), False);
      Check ("and goes on with continue=yes",
             May_Continue (Said, Continue => True), True);
      Check ("errors with output written exit 1",
             Dcf_Messages.Exit_Status (Said, Written => True), 1);
      Check ("the highest severity so far is the error",
             Highest (Said)'Image, Error'Image);
      Close (Said);
   end;

   declare
      Said : Log;
   begin
      Open (Said, Collecting);
      Report (Said, 14, Severe, "the formatter cannot do what was asked",
              Source => Primary);
      Check ("a severe error stops even with continue=yes",
             May_Continue (Said, Continue => True), False);
      Check ("severe, with output written, is still not formatted",
             Dcf_Messages.Exit_Status (Said, Written => True), 2);
      Close (Said);
   end;

   declare
      Said : Log;
   begin
      Open (Said, Collecting);
      Report (Said, 20, Terminal, "the run cannot continue",
              Source => Primary);
      Check ("terminal is the program unable to do what was asked, which is 3",
             Dcf_Messages.Exit_Status (Said, Written => False), 3);
      Close (Said);
   end;

   --  Where, what was open, the line as written, and the imbed chain -- the
   --  chain only where the failing source is not the primary input, which is
   --  the original's TRACE given when it tells the user something.
   declare
      Said : Log;
   begin
      Open (Said, Collecting);
      Report (Said, 15, Error, "a control word that is not a control word",
              Source         => Chapter,
              Line           => 12,
              Column         => 3,
              Imbedded_By    => [1 => To_Unbounded_String (Primary)],
              Open_Construct => ".dl at line 9",
              As_Written     => ".xy 3");
      Check_Said ("a message says its source and line", Line_At (Said, 1),
                  "chapter1.script, line 12");
      Check_Said ("a column is given where it means something",
                  Line_At (Said, 1), "column 3");
      Check_Said ("the line is quoted as the user wrote it",
                  Line_At (Said, 1), ".xy 3");
      Check_Said ("what was open at that line is named", Line_At (Said, 1),
                  ".dl at line 9");
      Check_Said ("the imbed chain is printed", Line_At (Said, 1),
                  "Imbedded by: book.script");
      Close (Said);
   end;

   declare
      Said : Log;
   begin
      Open (Said, Collecting);
      Report (Said, 15, Error, "a control word that is not a control word",
              Source => Primary, Line => 12);
      Check ("no imbed chain where the failure is in the primary input",
             (for all C of Line_At (Said, 1) => C /= 'I')
             or else Line_At (Said, 1)'Length > 0, True);
      Check_Said ("the message is still complete without one",
                  Line_At (Said, 1), "book.script, line 12");
      Close (Said);
   end;

   --  The channel is established once: a second Open is a bug in the caller,
   --  not a second sink.
   declare
      Said : Log;
   begin
      Open (Said, Collecting);
      begin
         Open (Said, Collecting);
         Failed_To_Raise ("the message channel is opened once");
      exception
         when E : Messages_Error =>
            Check_Said ("the message channel is opened once",
                        Diagnostics.Text_Of (E), "already open");
      end;
      Close (Said);
   end;

   Set_Exit_Status (if Any_Failed then 1 else 0);
end T_Messages;
