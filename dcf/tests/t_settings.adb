--  t_settings.adb -- the four channels a setting may come from, the options
--  of dcf/script-command.md section 5, and the library chains of section 2,
--  by calling Dcf_Settings (framework.md section 8, rule 13).
--
--  The point of nearly every assertion here is provenance. A run that
--  behaves as nobody asked is usually a variable set in a profile two years
--  ago, so every setting says which channel set it and, where that channel
--  is the environment, which variable.
--
--  What stays in tests/dcf/t-settings.rex is the command's own interface:
--  which word is an option and which is the document, and the exit status.
--  There the process is the subject rather than scaffolding.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Command_Line;  use Ada.Command_Line;
with Ada.Directories;   use Ada.Directories;
with Ada.Text_IO;       use Ada.Text_IO;
with Checks;            use Checks;
with Dcf_Settings;      use Dcf_Settings;
with Device_Default;
with Diagnostics;

procedure T_Settings is

   Work : constant String :=
     Compose (Compose (Compose (Compose (Current_Directory, "build"), "dcf"),
                       "tests"),
              "options");

   --  The environment, as the caller supplies it rather than as the process
   --  holds it: Take_Bound takes a function so that a test and an editor can
   --  bind a role without setting a variable in the program they are part of.
   function Bound_Device (Variable : String) return String is
     (if Variable = "ZOSCLONES_PSCRIPT_DEVICE" then "1403" else "");

   procedure Write_Options (Name : String; Text : String) is
      File : File_Type;
   begin
      Create (File, Out_File, Compose (Work, Name));
      Put (File, Text);
      Close (File);
   end Write_Options;

begin
   if Exists (Work) then
      Delete_Tree (Work);
   end if;
   Create_Path (Work);

   --  The documented defaults of section 5. A default changed without the
   --  specification changing is a bug, and this is what catches it.
   declare
      These : Settings;
   begin
      Start (These);
      Check ("the device default follows the platform",
             Value (These, "device"), Device_Default.Name);
      Check ("passes defaults to one", Value (These, "passes"), "1");
      Check ("the passes limit is the original's own maximum",
             Value (These, "passes-limit"), "4");
      Check ("syscmd is off", Value (These, "syscmd"), "no");
      Check ("redirect is off", Value (These, "redirect"), "no");
      Check ("the imbed depth is the original's",
             Value (These, "imbed-depth"), "8");
      Check ("a default says it is a default",
             Set_By (These, "passes")'Image, Default'Image);

      --  Within a channel the last value given wins, which is the original's
      --  rule for its mutually exclusive options: "no error results, although
      --  one option can cancel the effect of another".
      Set (These, "passes", "2", Command_Line);
      Set (These, "passes", "3", Command_Line);
      Check ("the last value in a channel wins", Value (These, "passes"), "3");
      Check_Said ("and provenance says where it came from",
                  Provenance (These, "passes"), "from the command line");
   end;

   --  Where that channel is the environment, provenance names the variable
   --  and not the word "environment": a user told "from the environment" has
   --  to go looking.
   declare
      These : Settings;
   begin
      Start (These);
      Take_Bound (These, Bound_Device'Unrestricted_Access);
      Check ("a bound setting is taken", Value (These, "device"), "1403");
      Check_Said ("and names the variable it came from",
                  Provenance (These, "device"),
                  "from ZOSCLONES_PSCRIPT_DEVICE");
      Set (These, "device", "letter", Command_Line);
      Check ("the command line overrides what was bound",
             Value (These, "device"), "letter");
   end;

   --  A chain is the option repeated, one library each, in the order
   --  searched. There is no separator character, because a colon is a drive
   --  letter on Windows, a semicolon is a shell metacharacter on POSIX and a
   --  comma is legal in a file name everywhere.
   declare
      These : Settings;
   begin
      Start (These);
      Set (These, "libraries.macros", "one", Command_Line);
      Set (These, "libraries.macros", "two", Command_Line);
      Check ("a chain is the option repeated",
             Chain_Length (These, Macros), 2);
      Check ("the first part is the first searched",
             Part (These, Macros, 1), "one");
      Check ("and the second is second", Part (These, Macros, 2), "two");
      Check ("a role nothing is bound to has an empty chain",
             Chain_Length (These, Segments), 0);
   end;

   --  An options file: additive, may name another, and the command line wins
   --  over it.
   declare
      These : Settings;
   begin
      Start (These);
      Write_Options ("more.opt", "device = 1403" & ASCII.LF
                     & "@shop=mvs" & ASCII.LF);
      Write_Options ("site.opt",
                     "# a shop options file" & ASCII.LF
                     & "passes=2" & ASCII.LF
                     & "format=markdown   # the renderer" & ASCII.LF
                     & "options=" & Compose (Work, "more.opt") & ASCII.LF);
      Take_Options_File (These, Compose (Work, "site.opt"));
      Check ("an options file sets options", Value (These, "passes"), "2");
      Check_Said ("and says it did", Provenance (These, "passes"),
                  "from an options file");
      Check ("a comment is not part of the value",
             Value (These, "format"), "markdown");
      Check ("an options file may name another",
             Value (These, "device"), "1403");
      Set (These, "format", "pdf", Command_Line);
      Check ("the command line wins over an options file",
             Value (These, "format"), "pdf");

      --  An option beginning with @ is kept for the document rather than
      --  refused, which is the original's own @user-option.
      Check ("an @ option is kept for the document", Kept_Count (These), 1);
      Check ("under its own name", Kept_Name (These, 1), "@shop");
      Check ("with its value", Value (These, "@shop"), "mvs");
   end;

   --  A cycle is refused, naming every file in it. Without the check,
   --  options=a where a says options=a reads until the run is out of stack,
   --  and the diagnostic for that is no diagnostic at all.
   declare
      These : Settings;
   begin
      Start (These);
      Write_Options ("a.opt", "options=" & Compose (Work, "b.opt") & ASCII.LF);
      Write_Options ("b.opt", "options=" & Compose (Work, "a.opt") & ASCII.LF);
      Take_Options_File (These, Compose (Work, "a.opt"));
      Failed_To_Raise ("a cycle of options files is refused");
   exception
      when E : Settings_Error =>
         --  Read twice, deliberately. Until 30 December 2026 Text_Of
         --  cleared what it returned, and this second read came back with
         --  the exception message cut at 200 characters, so "b.opt" -- past
         --  the cut -- was missing and this assertion failed. It is the
         --  demonstration that reading no longer clears.
         declare
            Said : constant String := Diagnostics.Text_Of (E);
         begin
            Check_Said ("a cycle of options files is refused", Said,
                        "reads itself");
            Check_Said ("and the refusal names every file in it", Said,
                        "b.opt");
         end;
   end;

   --  What is refused, each naming the option and the channel it came from.
   declare
      These : Settings;
   begin
      Start (These);
      Set (These, "devcie", "1403", Command_Line);
      Failed_To_Raise ("an unknown option is refused");
   exception
      when E : Settings_Error =>
         declare
            Said : constant String := Diagnostics.Text_Of (E);
         begin
            Check_Said ("an unknown option is refused", Said,
                        "is not an option of this");
            Check_Said ("and says which channel it came from", Said,
                        "from the command line");
         end;
   end;

   declare
      These : Settings;
   begin
      Start (These);
      Set (These, "format", "postscript", Options_File);
      Failed_To_Raise ("a value the option does not take is refused");
   exception
      when E : Settings_Error =>
         declare
            Said : constant String := Diagnostics.Text_Of (E);
         begin
            Check_Said ("a value the option does not take is refused", Said,
                        "is not a value format takes");
            Check_Said ("and lists what it does take", Said,
                        "text pdf docbook markdown");
            Check_Said ("and names the channel, which here is a file", Said,
                        "an options file");
         end;
   end;

   declare
      These : Settings;
   begin
      Start (These);
      Set (These, "passes", "maybe", Command_Line);
      Failed_To_Raise ("passes takes a count or the word settle");
   exception
      when E : Settings_Error =>
         Check_Said ("passes takes a count or the word settle",
                     Diagnostics.Text_Of (E), "a whole number or settle");
   end;

   --  A word is name=value, or a plain name where the value is a yes.
   declare
      These : Settings;
   begin
      Start (These);
      Set_Word (These, "quiet");
      Set_Word (These, "trace=macros");
      Check ("a plain name is a yes", Value (These, "quiet"), "yes");
      Check ("and name=value is itself", Value (These, "trace"), "macros");
   end;

   Set_Exit_Status (if Any_Failed then 1 else 0);
end T_Settings;
