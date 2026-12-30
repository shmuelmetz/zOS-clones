--  pscript.adb -- the PSCRIPT command (script-command.md).
--
--  A wrapper: it turns words into settings, calls the formatter, and turns
--  the result into messages and an exit status (section 1). The formatter is
--  not written yet, so what this does today is everything up to the call:
--  read the four channels in their order, settle every setting, and report
--  what was settled and from where. --show-settings is that report, and it
--  is how a user finds out why a run behaved as nobody asked.
--
--  The name is Shmuel's own, chosen so as not to collide with util-linux's
--  script. Written by Claude (Opus 5) for the zOS-clones project, 29
--  December 2026.

with Ada.Command_Line;         use Ada.Command_Line;
with Ada.Environment_Variables;
with Ada.Text_IO;              use Ada.Text_IO;
with Dcf_Messages;             use Dcf_Messages;
with Dcf_Settings;             use Dcf_Settings;
with Diagnostics;

procedure Pscript is

   function From_Environment (Variable : String) return String is
     (if Ada.Environment_Variables.Exists (Variable)
      then Ada.Environment_Variables.Value (Variable) else "");

   procedure Usage is
   begin
      Put_Line ("pscript [option ...] <document>"
                & "  |  pscript --show-settings [option ...]"
                & "  |  pscript --options");
      Put_Line ("An option is name=value, or a plain name where the value is"
                & " a yes.");
   end Usage;

   These    : Settings;
   Said     : Log;
   Show     : Boolean := False;
   List     : Boolean := False;
   Operands : Natural := 0;
   Document : Natural := 0;

begin
   Start (These);

   --  The channels in the order of section 4: the defaults are in place, then
   --  what the caller bound before the run, then the command line. An
   --  options file is read where options= names one, which is the one
   --  channel that can be named from another.
   Take_Bound (These, From_Environment'Unrestricted_Access);

   --  The message channel is established before any other setting is
   --  interpreted (section 6). The original says so in its own way -- "The
   --  MESSAGE option should always be specified before any other command
   --  option" -- and the reason is plain: a complaint about option two has
   --  nowhere to go if option five says where messages live. So the two
   --  options that say where messages go are taken out of the command line
   --  first, and only then is anything else read.
   for I in 1 .. Argument_Count loop
      declare
         Word : constant String := Argument (I);
      begin
         if Word'Length > 9
           and then (Word (Word'First .. Word'First + 8) = "messages="
                     or else (Word'Length > 14
                              and then Word (Word'First .. Word'First + 13)
                                       = "messages-when="))
         then
            Set_Word (These, Word);
         end if;
      exception
         when E : Settings_Error =>
            --  On the default sink: the setting under complaint is the one
            --  that says where complaints go.
            Put_Line (Standard_Error, "pscript: " & Diagnostics.Text_Of (E));
            Set_Exit_Status (2);
            return;
      end;
   end loop;

   begin
      Open (Said,
            Kind      => (if Value (These, "messages") = "" then To_Console
                          else To_File),
            File_Name => Value (These, "messages"),
            Reported  => (if Value (These, "messages-when") = "appended"
                          then Appended else Interleaved));
   exception
      when E : Messages_Error =>
         Put_Line (Standard_Error, "pscript: " & Diagnostics.Text_Of (E));
         Set_Exit_Status (2);
         return;
   end;

   --  An options file named in either of the first two channels is read
   --  before the command line, so that the command line is last and wins
   --  (section 4). One named on the command line is read as it is met, in the
   --  loop below, for the same reason: the words are taken in the order
   --  written.
   if Value (These, "options") /= "" then
      begin
         Take_Options_File (These, Value (These, "options"));
      exception
         when E : Settings_Error =>
            Report (Said, 2, Severe, Diagnostics.Text_Of (E),
                    Source => Value (These, "options"));
            Close (Said);
            Set_Exit_Status (Ada.Command_Line.Exit_Status
           (Dcf_Messages.Exit_Status (Said, Written => False)));
            return;
      end;
   end if;

   for I in 1 .. Argument_Count loop
      if Argument (I) = "--show-settings" then
         Show := True;
      elsif Argument (I) = "--options" then
         List := True;
      elsif Argument (I) = "--help" then
         Usage;
         return;
      else
         begin
            --  A word with no = and no option of that name is the document,
            --  which is the operand (section 2). An option misspelt is
            --  refused rather than taken for a document: a document named
            --  "devcie=1403" is not what anybody meant.
            if (for all C of Argument (I) => C /= '=')
              and then not Is_Option (Argument (I))
            then
               Operands := Operands + 1;
               Document := I;
            elsif Argument (I)'Length > 8
              and then Argument (I) (Argument (I)'First
                                     .. Argument (I)'First + 7) = "options="
            then
               Set_Word (These, Argument (I));
               Take_Options_File
                 (These,
                  Argument (I) (Argument (I)'First + 8 .. Argument (I)'Last));
            else
               Set_Word (These, Argument (I));
            end if;
         exception
            when E : Settings_Error =>
               Report (Said, 1, Severe, Diagnostics.Text_Of (E),
                       Source => "the command line");
               Close (Said);
               Set_Exit_Status (Ada.Command_Line.Exit_Status
           (Dcf_Messages.Exit_Status (Said, Written => False)));
               return;
         end;
      end if;
   end loop;

   if List then
      for N in 1 .. Known_Count loop
         Put_Line (Known_Name (N) & " = " & Default_Of (Known_Name (N)));
      end loop;
      Close (Said);
      return;
   end if;

   if Show then
      for N in 1 .. Known_Count loop
         Put_Line (Provenance (These, Known_Name (N)));
      end loop;
      for Role in Library_Role loop
         if Chain_Length (These, Role) > 0 then
            Put (Role'Image & " chain:");
            for N in 1 .. Chain_Length (These, Role) loop
               Put (" " & Part (These, Role, N));
            end loop;
            New_Line;
         end if;
      end loop;
      for N in 1 .. Kept_Count (These) loop
         Put_Line ("kept for the document: " & Kept_Name (These, N) & "="
                   & Value (These, Kept_Name (These, N)));
      end loop;
      Close (Said);
      return;
   end if;

   if Operands = 0 then
      Usage;
      Set_Exit_Status (2);
      return;
   end if;

   --  The formatter is not written. Rule 0e: a command that cannot do what
   --  it was asked changes nothing and says so, rather than writing an empty
   --  file and exiting 0. Terminal is the severity for it -- the run cannot
   --  continue at all -- and 3 is its exit status: the program could not do
   --  what it was asked, which is exactly the case.
   Report (Said, 9, Terminal,
           "the formatter is not written yet, so nothing was formatted. The"
           & " settings are read and --show-settings reports them.",
           Source => Argument (Document));
   Close (Said);
   Set_Exit_Status (Ada.Command_Line.Exit_Status
           (Dcf_Messages.Exit_Status (Said, Written => False)));
end Pscript;
