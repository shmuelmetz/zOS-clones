--  dcf_settings.adb -- the body of Dcf_Settings. See the specification for
--  what a channel is and why a setting carries the one that set it.

with Ada.Characters.Handling;  use Ada.Characters.Handling;
with Ada.Strings.Fixed;        use Ada.Strings.Fixed;
with Ada.Text_IO;           use Ada.Text_IO;
with Device_Default;
with Diagnostics;

package body Dcf_Settings is

   --  Section 5's table, in its order, each with its default and what it
   --  accepts. A table and not a case statement: help prints it, a test
   --  compares against it, and an option added to the specification is one
   --  line here rather than three places to keep in step.
   --
   --  Takes: "" is any string, "yes no" a boolean, "count" a whole number,
   --  and anything else is the list of values it takes, blank separated. A
   --  default of "(platform)" is filled in by Start from the operating-system
   --  body, as the device default is (Shmuel, 29 December 2026: "make
   --  default platform dependent").
   type Option is record
      Name    : access constant String;
      Default : access constant String;
      Takes   : access constant String;
      Chain   : Boolean := False;
   end record;

   N_Text  : aliased constant String := "libraries.text";
   N_Mac   : aliased constant String := "libraries.macros";
   N_Seg   : aliased constant String := "libraries.segments";
   N_Fon   : aliased constant String := "libraries.fonts";
   N_Dic   : aliased constant String := "libraries.dictionaries";
   N_Dev   : aliased constant String := "libraries.devices";
   N_Prof  : aliased constant String := "profile";
   N_NoPro : aliased constant String := "noprofile";
   N_Names : aliased constant String := "names";
   N_Hand  : aliased constant String := "input-is-handle";
   N_Dial  : aliased constant String := "dialect";
   N_Pass  : aliased constant String := "passes";
   N_PLim  : aliased constant String := "passes-limit";
   N_Cont  : aliased constant String := "continue";
   N_Devc  : aliased constant String := "device";
   N_Form  : aliased constant String := "format";
   N_Out   : aliased constant String := "out";
   N_Msg   : aliased constant String := "messages";
   N_MWhen : aliased constant String := "messages-when";
   N_Ans   : aliased constant String := "answers";
   N_Toc   : aliased constant String := "contents";
   N_Wrt   : aliased constant String := "written";
   N_Redir : aliased constant String := "redirect";
   N_Pages : aliased constant String := "pages";
   N_Index : aliased constant String := "index";
   N_Spell : aliased constant String := "spellcheck";
   N_Sys   : aliased constant String := "syscmd";
   N_Opts  : aliased constant String := "options";
   N_Norm  : aliased constant String := "normalize";
   N_InCp  : aliased constant String := "input-codepage";
   N_OutCp : aliased constant String := "output-codepage";
   N_Depth : aliased constant String := "imbed-depth";
   N_Quiet : aliased constant String := "quiet";
   N_Trace : aliased constant String := "trace";

   Empty    : aliased constant String := "";
   Yes_No   : aliased constant String := "yes no";
   Count_S  : aliased constant String := "count";
   Any      : aliased constant String := "";
   No       : aliased constant String := "no";
   One      : aliased constant String := "1";
   Four     : aliased constant String := "4";
   Eight    : aliased constant String := "8";
   Off      : aliased constant String := "off";
   Platform : aliased constant String := "(platform)";
   Text_S   : aliased constant String := "text";
   Native   : aliased constant String := "native";
   Dcf_S    : aliased constant String := "dcf";
   None_S   : aliased constant String := "none";
   Utf8     : aliased constant String := "utf-8";
   All_S    : aliased constant String := "all";
   Own      : aliased constant String := "own";

   Names_V  : aliased constant String := "native cms tso";
   Dial_V   : aliased constant String := "dcf waterloo";
   Form_V   : aliased constant String := "text pdf docbook markdown";
   MWhen_V  : aliased constant String := "interleaved appended";
   Norm_V   : aliased constant String := "none nfc nfd nfkc nfkd";
   Trace_V  : aliased constant String := "off macros symbols io all";
   Pass_V   : aliased constant String := "count settle";
   Inter    : aliased constant String := "interleaved";

   Table : constant array (Positive range <>) of Option :=
     [(N_Text'Access,  Own'Access,      Any'Access,      Chain => True),
      (N_Mac'Access,   Empty'Access,    Any'Access,      Chain => True),
      (N_Seg'Access,   Empty'Access,    Any'Access,      Chain => True),
      (N_Fon'Access,   Empty'Access,    Any'Access,      Chain => True),
      (N_Dic'Access,   Empty'Access,    Any'Access,      Chain => True),
      (N_Dev'Access,   Empty'Access,    Any'Access,      Chain => True),
      (N_Prof'Access,  Empty'Access,    Any'Access,      Chain => False),
      (N_NoPro'Access, No'Access,       Yes_No'Access,   Chain => False),
      (N_Names'Access, Native'Access,   Names_V'Access,  Chain => False),
      (N_Hand'Access,  No'Access,       Yes_No'Access,   Chain => False),
      (N_Dial'Access,  Dcf_S'Access,    Dial_V'Access,   Chain => False),
      (N_Pass'Access,  One'Access,      Pass_V'Access,   Chain => False),
      (N_PLim'Access,  Four'Access,     Count_S'Access,  Chain => False),
      (N_Cont'Access,  No'Access,       Yes_No'Access,   Chain => False),
      (N_Devc'Access,  Platform'Access, Any'Access,      Chain => False),
      (N_Form'Access,  Text_S'Access,   Form_V'Access,   Chain => False),
      (N_Out'Access,   Empty'Access,    Any'Access,      Chain => False),
      (N_Msg'Access,   Empty'Access,    Any'Access,      Chain => False),
      (N_MWhen'Access, Inter'Access,    MWhen_V'Access,  Chain => False),
      (N_Ans'Access,   Empty'Access,    Any'Access,      Chain => False),
      (N_Toc'Access,   Empty'Access,    Any'Access,      Chain => False),
      (N_Wrt'Access,   Empty'Access,    Any'Access,      Chain => False),
      (N_Redir'Access, No'Access,       Yes_No'Access,   Chain => False),
      (N_Pages'Access, All_S'Access,    Any'Access,      Chain => False),
      (N_Index'Access, No'Access,       Yes_No'Access,   Chain => False),
      (N_Spell'Access, No'Access,       Yes_No'Access,   Chain => False),
      (N_Sys'Access,   No'Access,       Yes_No'Access,   Chain => False),
      (N_Opts'Access,  Empty'Access,    Any'Access,      Chain => False),
      (N_Norm'Access,  None_S'Access,   Norm_V'Access,   Chain => False),
      (N_InCp'Access,  Empty'Access,    Any'Access,      Chain => False),
      (N_OutCp'Access, Utf8'Access,     Any'Access,      Chain => False),
      (N_Depth'Access, Eight'Access,    Count_S'Access,  Chain => False),
      (N_Quiet'Access, No'Access,       Yes_No'Access,   Chain => False),
      (N_Trace'Access, Off'Access,      Trace_V'Access,  Chain => False)];

   function Index_Of (Name : String) return Natural is
   begin
      for I in Table'Range loop
         if Table (I).Name.all = Name then
            return I;
         end if;
      end loop;
      return 0;
   end Index_Of;

   function Role_Of (Name : String) return Library_Role is
     (if Name = N_Text then Text
      elsif Name = N_Mac then Macros
      elsif Name = N_Seg then Segments
      elsif Name = N_Fon then Fonts
      elsif Name = N_Dic then Dictionaries
      else Device_Library);

   function Is_Count (Text : String) return Boolean is
     (Text'Length > 0 and then (for all C of Text => C in '0' .. '9'));

   function Accepts (Takes, Value : String) return Boolean is
      First : Positive := Takes'First;
   begin
      if Takes = Any then
         return True;
      elsif Takes = Count_S then
         return Is_Count (Value);
      elsif Takes = Pass_V then
         --  passes= is a count or the word settle (section 3); the count is
         --  held to passes-limit= by the formatter, not here.
         return Is_Count (Value) or else Value = "settle";
      end if;
      while First <= Takes'Last loop
         declare
            Last : Natural := Index (Takes (First .. Takes'Last), " ");
         begin
            if Last = 0 then
               Last := Takes'Last + 1;
            end if;
            if Takes (First .. Last - 1) = Value then
               return True;
            end if;
            First := Last + 1;
         end;
      end loop;
      return False;
   end Accepts;

   function Variable_Of (Name : String) return String is
      Upper : String := To_Upper (Name);
   begin
      for I in Upper'Range loop
         if Upper (I) = '.' or else Upper (I) = '-' then
            Upper (I) := '_';
         end if;
      end loop;
      return "ZOSCLONES_PSCRIPT_" & Upper;
   end Variable_Of;

   --  The words a diagnostic uses for a channel. Bound names the variable,
   --  because "from the environment" sends a user looking and this does not.
   function Named (From : Channel; Option_Name : String) return String is
     (case From is
         when Default      => "the documented default",
         when Bound        => Variable_Of (Option_Name),
         when Options_File => "an options file",
         when Command_Line => "the command line");

   procedure Start (These : out Settings) is
   begin
      for O of Table loop
         These.Values.Include
           (O.Name.all,
            (if O.Default.all = Platform then Device_Default.Name
             else O.Default.all));
         These.Channels.Include (O.Name.all, Default);
      end loop;
   end Start;

   procedure Set (These : in out Settings;
                  Name  : String;
                  Value : String;
                  From  : Channel)
   is
      Where : constant Natural := Index_Of (Name);
   begin
      --  An @ option is kept for the document rather than refused: section 4,
      --  and the original's own @user-option before it.
      if Name'Length > 1 and then Name (Name'First) = '@' then
         if not These.Values.Contains (Name) then
            These.Kept.Append (Name);
         end if;
         These.Values.Include (Name, Value);
         These.Channels.Include (Name, From);
         return;
      end if;

      --  A system variable's name is the document's too, and the original's
      --  SYSVAR is where it comes from.
      if Name'Length > 7
        and then Name (Name'First .. Name'First + 6) = "sysvar."
      then
         if not These.Values.Contains (Name) then
            These.Kept.Append (Name);
         end if;
         These.Values.Include (Name, Value);
         These.Channels.Include (Name, From);
         return;
      end if;

      if Where = 0 then
         Diagnostics.Fail
           (Settings_Error'Identity,
            Name & " is not an option of this command, and an option a shop"
            & " adds begins with @ (script-command.md section 4); it came"
            & " from " & Named (From, Name));
      end if;

      if not Accepts (Table (Where).Takes.all, Value) then
         Diagnostics.Fail
           (Settings_Error'Identity,
            Name & "=" & Value & " is not a value " & Name & " takes; it takes "
            & (if Table (Where).Takes.all = Count_S then "a whole number"
               elsif Table (Where).Takes.all = Pass_V
               then "a whole number or settle"
               else Table (Where).Takes.all)
            & ", and this one came from " & Named (From, Name));
      end if;

      --  A chain is built up, one part per statement of the option, in the
      --  order searched; Value answers with the whole chain so far, which is
      --  what a diagnostic quotes.
      if Table (Where).Chain then
         These.Parts (Role_Of (Name)).Append (Value);
         These.Values.Include
           (Name, (if These.Channels.Element (Name) = Default
                   then Value
                   else These.Values.Element (Name) & " " & Value));
      else
         These.Values.Include (Name, Value);
      end if;
      These.Channels.Include (Name, From);
      if From = Bound then
         These.Variable.Include (Name, Variable_Of (Name));
      end if;
   end Set;

   procedure Set_Word (These : in out Settings;
                       Word  : String;
                       From  : Channel := Command_Line)
   is
      --  Trimmed around the =, because an options file is written as a
      --  device description is -- "device = 1403", blanks not significant --
      --  and a channel that accepted only the unspaced form would refuse a
      --  file a user had every reason to think correct. Found on 30 December
      --  2026 by the first test that called this rather than running the
      --  command: the command's own words never have blanks around the =,
      --  since a shell has split them already.
      Trimmed : constant String := Trim (Word, Ada.Strings.Both);
      Eq      : constant Natural := Index (Trimmed, "=");
   begin
      if Trimmed'Length = 0 then
         Diagnostics.Fail (Settings_Error'Identity,
                           "an empty word is not an option");
      elsif Eq = 0 then
         --  "a plain name where the value is a yes" (section 5).
         Set (These, Trimmed, "yes", From);
      elsif Eq = Trimmed'First then
         Diagnostics.Fail
           (Settings_Error'Identity,
            Trimmed & " names no option: a word is name=value, or a plain"
            & " name where the value is a yes (script-command.md section 5)");
      else
         Set (These,
              Trim (Trimmed (Trimmed'First .. Eq - 1), Ada.Strings.Both),
              Trim (Trimmed (Eq + 1 .. Trimmed'Last), Ada.Strings.Both),
              From);
      end if;
   end Set_Word;

   procedure Take_Bound (These : in out Settings; From_Variable : Look_Up) is
   begin
      for O of Table loop
         declare
            Bound_To : constant String :=
              From_Variable (Variable_Of (O.Name.all));
         begin
            if Bound_To /= "" then
               Set (These, O.Name.all, Bound_To, Bound);
            end if;
         end;
      end loop;
   end Take_Bound;

   procedure Take_Options_File (These : in out Settings; Named : String) is

      --  The files being read, innermost last. A file naming itself, or one
      --  already open further out, is a cycle: without this, options=a where
      --  a says options=a reads until the run is out of stack, and the
      --  diagnostic for that is no diagnostic at all.
      --  Marks is the trail with a delimiter around each name, so that a
      --  name which is part of another's is not mistaken for it; Trail is the
      --  same trail in the words the diagnostic uses.
      procedure Read (Name : String; Marks : String; Trail : String) is
         File : File_Type;
      begin
         if Index (Marks, ASCII.NUL & Name & ASCII.NUL) /= 0 then
            Diagnostics.Fail
              (Settings_Error'Identity,
               "the options file " & Name & " reads itself: "
               & Trail & " -> " & Name
               & ". An options file may name another but not a cycle"
               & " (script-command.md section 4)");
         end if;
         begin
            Open (File, In_File, Name);
         exception
            when others =>
               Diagnostics.Fail
                 (Settings_Error'Identity,
                  "the options file " & Name & " cannot be read");
         end;
         while not End_Of_File (File) loop
            declare
               Line : constant String := Get_Line (File);
               Hash : constant Natural := Index (Line, "#");
               Word : constant String :=
                 Trim ((if Hash = 0 then Line
                        else Line (Line'First .. Hash - 1)), Ada.Strings.Both);
            begin
               if Word /= "" then
                  --  options= inside an options file names the next file to
                  --  read, there and then, so that the order of the whole is
                  --  the order of the words.
                  if Word'Length > 8
                    and then Word (Word'First .. Word'First + 7) = "options="
                  then
                     Read (Word (Word'First + 8 .. Word'Last),
                           Marks & ASCII.NUL & Name & ASCII.NUL,
                           (if Trail = "" then Name else Trail & " -> " & Name));
                  else
                     Set_Word (These, Word, Options_File);
                  end if;
               end if;
            end;
         end loop;
         Close (File);
      end Read;

   begin
      Read (Named, "", "");
   end Take_Options_File;

   function Value (These : Settings; Name : String) return String is
     (if These.Values.Contains (Name)
      then These.Values.Element (Name) else "");

   function Set_By (These : Settings; Name : String) return Channel is
     (if These.Channels.Contains (Name)
      then These.Channels.Element (Name) else Default);

   --  What an unset option is shown as. A stream's default is the standard
   --  stream and has no spelling as a file name; everything else unset is
   --  nothing, and saying "(the standard stream)" for an empty library chain
   --  -- which is what the first draft of this did -- is a report that
   --  misleads the one user who most needs it.
   function Shown_As (Name, Of_Value : String) return String is
     (if Of_Value /= "" then Of_Value
      elsif Name = "out" then "(standard output)"
      elsif Name = "messages" then "(standard error)"
      elsif Name = "answers" then "(the terminal)"
      else "(nothing)");

   function Provenance (These : Settings; Name : String) return String is
      Shown : constant String := Shown_As (Name, Value (These, Name));
   begin
      return Name & "=" & Shown & ", from " & Named (Set_By (These, Name), Name);
   end Provenance;

   function Chain_Length
     (These : Settings; Role : Library_Role) return Natural is
     (Natural (These.Parts (Role).Length));

   function Part
     (These : Settings; Role : Library_Role; N : Positive) return String is
     (These.Parts (Role).Element (N));

   function Kept_Count (These : Settings) return Natural is
     (Natural (These.Kept.Length));

   function Kept_Name (These : Settings; N : Positive) return String is
     (These.Kept.Element (N));

   function Is_Option (Name : String) return Boolean is
     (Index_Of (Name) /= 0
      or else (Name'Length > 1 and then Name (Name'First) = '@')
      or else (Name'Length > 7
               and then Name (Name'First .. Name'First + 6) = "sysvar."));

   function Known_Count return Natural is (Table'Length);

   function Known_Name (N : Positive) return String is (Table (N).Name.all);

   function Default_Of (Name : String) return String is
      Where : constant Natural := Index_Of (Name);
   begin
      if Where = 0 then
         return "";
      elsif Table (Where).Default.all = Platform then
         return Device_Default.Name;
      end if;
      return Table (Where).Default.all;
   end Default_Of;

end Dcf_Settings;
