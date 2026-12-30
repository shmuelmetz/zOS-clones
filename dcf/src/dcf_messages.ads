--  dcf_messages.ads -- what a message carries, where messages go, and the
--  exit status a run ends with (script-command.md sections 6 and 7).
--
--  Four things are unconditional here that the original makes parameters of
--  its MESSAGE option, because withholding them is how a user ends up unable
--  to find an error and because a 3270 line is 80 columns wide and ours is
--  not: the identifier, where (the source, the line, and the column where a
--  column means anything), the imbed chain back to the primary input, and
--  what was open at that line.
--
--  Severity is the message's, not the option's. The original: with CONTINUE,
--  processing goes on "unless a severe or terminal error is encountered". So
--  each message carries a severity, and continue= decides only what happens
--  at the severities where there is a choice.
--
--  A message is reported once, however many passes meet it. The passes read
--  the document from the start each time, so a warning on pass one is met
--  again on pass two, and reporting it twice would tell a user that
--  something happened twice.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 29 December 2026.

with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Strings.Unbounded;  use Ada.Strings.Unbounded;
with Ada.Containers.Indefinite_Vectors;

package Dcf_Messages is

   Messages_Error : exception;

   --  Section 6's table. The order is the type's own, so that "a severity at
   --  least this high" is the enumeration's own comparison.
   type Severity is (Warning, Error, Severe, Terminal);

   --  What a message identifier looks like, and why it is printed. Every
   --  message has one, so that a user can search for it, a shop can put it
   --  in a runbook, and a translation can carry the same identifier as the
   --  English. The form is PSC, a number, and a letter for the severity, as
   --  the original's own DSMnnnx is formed -- W, E, S, T here.
   function Identifier (Number : Positive; Of_Severity : Severity)
                        return String;

   --  Where a message is written. Collecting is for the test suite, which
   --  must read what was reported rather than look at a terminal; Both is
   --  the original's own case of a terminal that is also keeping a log.
   type Sink_Kind is (To_Console, To_File, To_Both, Collecting);

   --  The original's DELAY: appended is for a terminal that is also showing
   --  the document, where a message in the middle of the text is worse than
   --  a message at the end.
   type When_Reported is (Interleaved, Appended);

   type Log is limited private;

   --  The message channel is established before any other setting is
   --  interpreted (section 6), so Open takes it and nothing else: a complaint
   --  about option two has nowhere to go if option five says where messages
   --  live. A bad file is refused here, on the default sink, which is the one
   --  case where a diagnostic must not trust the settings.
   procedure Open (This      : in out Log;
                   Kind      : Sink_Kind;
                   File_Name : String := "";
                   Reported  : When_Reported := Interleaved);

   --  Report one message. Pass is the formatting pass that met it; Source and
   --  Line is an INTEGER, and that is the whole story for every input DCF
   --  reads today: a physical line number, or an ISPF sequence number, which
   --  is digits in columns of the record. WYLBUR's numbers are the
   --  fractional ones, and x.y is for WYLBUR input alone (framework.md
   --  section 4.1, "ISPF and WYLBUR numbering"; Shmuel, 30 December 2026);
   --  when DCF comes to read such input, the citation takes that form there
   --  and nowhere else.
   --
   --  Line say where, and Column where a column means anything (0 where it
   --  does not). Imbedded_By is the stack from the failing source back to the
   --  primary input, innermost first, printed only where the failing source
   --  is not the primary input -- which is the original's TRACE, given when
   --  it tells the user something. Open_Construct is the tag or macro open at
   --  that line, and As_Written the control word or tag that failed in the
   --  form the user wrote it.
   --  Strings and not pointers: an imbed chain is built where the failure
   --  is met, from sources the formatter holds on its own stack, and a
   --  pointer would have to outlive them.
   type Sources is array (Positive range <>) of Unbounded_String;

   procedure Report (This           : in out Log;
                     Number         : Positive;
                     Of_Severity    : Severity;
                     Text           : String;
                     Source         : String;
                     Line           : Natural := 0;
                     Column         : Natural := 0;
                     Pass           : Positive := 1;
                     Imbedded_By    : Sources := [];
                     Open_Construct : String := "";
                     As_Written     : String := "");

   --  Whether the run may go on, which is continue= and the severity
   --  together: at warning it goes on either way, at severe and terminal it
   --  stops either way, and error is the one severity the option decides
   --  (section 6).
   function May_Continue (This : Log; Continue : Boolean) return Boolean;

   --  The counts, each distinct message counted once however many passes met
   --  it, and the whole report for a caller that is not a shell -- an editor,
   --  the test suite -- which is given the counts and never has to parse a
   --  number (section 7).
   function Count (This : Log; Of_Severity : Severity) return Natural;
   function Highest (This : Log) return Severity;
   function Reported_Any (This : Log) return Boolean;

   --  What Collecting collected, and what Appended has yet to write: the
   --  lines in the order they were reported.
   function Line_Count (This : Log) return Natural;
   function Line_At (This : Log; N : Positive) return String;

   --  Write what was held back, which is what messages-when=appended means,
   --  and close the file where there is one. Writing twice writes nothing
   --  the second time: a run that ends twice is a bug, not two reports.
   procedure Close (This : in out Log);

   --  Section 7. Written is whether output reached the output file, which
   --  decides between 1 and 2: formatted with errors, or not formatted.
   function Exit_Status (This : Log; Written : Boolean) return Natural;

private

   package String_Vectors is new Ada.Containers.Indefinite_Vectors
     (Index_Type => Positive, Element_Type => String);

   --  A message already reported, keyed by identifier, source and line, as
   --  section 6 says it is; the element is the passes that met it, so that a
   --  message occurring on some passes and not others is visible as such.
   package Pass_Maps is new Ada.Containers.Indefinite_Ordered_Maps
     (Key_Type => String, Element_Type => String);

   type Counts is array (Severity) of Natural;

   type Log is limited record
      Kind      : Sink_Kind := To_Console;
      Reported  : When_Reported := Interleaved;
      File_Name : String_Vectors.Vector;   --  none or one
      Held      : String_Vectors.Vector;
      Seen      : Pass_Maps.Map;
      Tally     : Counts := [others => 0];
      Closed    : Boolean := False;
      Opened    : Boolean := False;
   end record;

end Dcf_Messages;
