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
            Put_Line (Standard_Error, "pscript: " & Diagnostics.Text_Of (E));
            Set_Exit_Status (2);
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
               Put_Line (Standard_Error, "pscript: " & Diagnostics.Text_Of (E));
               Set_Exit_Status (2);
               return;
         end;
      end if;
   end loop;

   if List then
      for N in 1 .. Known_Count loop
         Put_Line (Known_Name (N) & " = " & Default_Of (Known_Name (N)));
      end loop;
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
      return;
   end if;

   if Operands = 0 then
      Usage;
      Set_Exit_Status (2);
      return;
   end if;

   --  The formatter is not written. Rule 0e: a command that cannot do what
   --  it was asked changes nothing and says so, rather than writing an empty
   --  file and exiting 0.
   Put_Line (Standard_Error,
             "pscript: " & Argument (Document) & " was not formatted: the"
             & " formatter is not written yet. The settings are read and"
             & " --show-settings reports them.");
   Set_Exit_Status (3);
end Pscript;
