--  dcf_settings.ads -- one value per option, each with the channel it came
--  from, and the library chain per role (script-command.md sections 2, 4
--  and 5; design.md section 1.2.1).
--
--  The four channels of section 4 are a documented default, what the caller
--  bound before the run, an options file, and the command line, in that
--  order; within a channel the last value given wins, and between channels
--  the later channel wins. Every setting records which channel set it, so a
--  diagnostic can say "device=1403, from ZOSCLONES_PSCRIPT_DEVICE" -- which
--  is a thing users need when a run behaves as nobody asked and the reason
--  is a variable set in a profile two years ago.
--
--  The formatter is given a Settings and never reads the process: a shell
--  invocation, an editor's FORMAT line command and the test suite differ in
--  all of it, and two documents must be formattable in one program with
--  different answers (script-command.md section 1).
--
--  Written by Claude (Opus 5) for the zOS-clones project, 29 December 2026.

with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Containers.Indefinite_Vectors;

package Dcf_Settings is

   Settings_Error : exception;

   --  Where a setting came from, in the order the channels are read. The
   --  order is the type's own, so that Later_Than is the enumeration's "<"
   --  and no table can disagree with the specification.
   type Channel is (Default, Bound, Options_File, Command_Line);

   --  The roles of section 2. Every role exists from the start, empty where
   --  nothing is bound to it, because a reference to an empty chain is
   --  refused with the role's name and a user can act on that, where
   --  "library not found" tells them nothing.
   type Library_Role is
     (Text, Macros, Segments, Fonts, Dictionaries, Device_Library);

   type Settings is limited private;

   --  Start from the documented defaults of section 5. Nothing is left
   --  unset that has a default, and nothing is given one that does not --
   --  the input, for instance, which is the operand.
   procedure Start (These : out Settings);

   --  Set one option, as the given channel. Name is the option's name as
   --  section 5 spells it ("device", "passes", "libraries.text",
   --  "sysvar.foo", "@shop"); a plain option with no value is "yes".
   --  Refuses, naming the option and the channel, where the name is not an
   --  option and does not begin with "@", or the value is not one the option
   --  takes.
   procedure Set (These   : in out Settings;
                  Name    : String;
                  Value   : String;
                  From    : Channel);

   --  One command-line word, "name=value" or a plain "name". Refuses a word
   --  that is neither.
   procedure Set_Word (These : in out Settings;
                       Word  : String;
                       From  : Channel := Command_Line);

   --  The environment of section 4: ZOSCLONES_PSCRIPT_<option>, with the
   --  option's dots as underscores, read as the Bound channel. Look_Up is
   --  given by the caller rather than read from the process here, so that
   --  the test suite and an editor can bind a role without setting a
   --  variable in the program they are part of.
   type Look_Up is access function (Variable : String) return String;
   procedure Take_Bound (These : in out Settings; From_Variable : Look_Up);

   --  An options file: one option a line, "#" to end of line a comment, as a
   --  device description is written (device-description.md section 2). It is
   --  additive and may name another, since the original's own OPTIONS files
   --  nest -- "in addition to options you specify with the SCRIPT command and
   --  with other options files" -- and a cycle is refused, naming the file.
   --  options= cannot come from the file it names (section 4).
   procedure Take_Options_File (These : in out Settings; Named : String);

   --  The value of an option, and the channel that set it. Value is "" and
   --  Set_By is Default for an option nothing has set.
   function Value  (These : Settings; Name : String) return String;
   function Set_By (These : Settings; Name : String) return Channel;

   --  Where a value came from, in the words a diagnostic uses:
   --  "device=1403, from ZOSCLONES_PSCRIPT_DEVICE".
   function Provenance (These : Settings; Name : String) return String;

   --  A chain is the option repeated, one library each, in the order
   --  searched (section 5, decided 29 December 2026). There is no separator
   --  character: a colon is a drive letter on Windows, a semicolon is a
   --  shell metacharacter on POSIX, and a comma is legal in a file name
   --  everywhere.
   function Chain_Length (These : Settings; Role : Library_Role) return Natural;
   function Part (These : Settings; Role : Library_Role; N : Positive)
                  return String;

   --  The @ options of section 4, kept for the document to read through .GS
   --  rather than refused: that is how a dialect or a shop adds an option
   --  without a change to this command.
   function Kept_Count (These : Settings) return Natural;
   function Kept_Name  (These : Settings; N : Positive) return String;

   --  Every option this command knows, in the order of section 5's table,
   --  which is what help prints and what a test compares against.
   --  Whether a word names an option this command knows, which is how the
   --  command tells an option from the operand: a word with no "=" is the
   --  document unless it is a plain option.
   function Is_Option (Name : String) return Boolean;

   function Known_Count return Natural;
   function Known_Name (N : Positive) return String;
   function Default_Of (Name : String) return String;

private

   package Value_Maps is new Ada.Containers.Indefinite_Ordered_Maps
     (Key_Type => String, Element_Type => String);
   package Channel_Maps is new Ada.Containers.Indefinite_Ordered_Maps
     (Key_Type => String, Element_Type => Channel);
   package String_Vectors is new Ada.Containers.Indefinite_Vectors
     (Index_Type => Positive, Element_Type => String);

   type Chains is array (Library_Role) of String_Vectors.Vector;

   type Settings is limited record
      Values   : Value_Maps.Map;
      Channels : Channel_Maps.Map;
      Variable : Value_Maps.Map;   --  the variable a Bound value came from
      Parts    : Chains;
      Kept     : String_Vectors.Vector;
   end record;

end Dcf_Settings;
