--  dcf_messages.adb -- the body of Dcf_Messages. See the specification for
--  what a message carries and why the identifier is never withheld.

with Ada.Strings;           use Ada.Strings;
with Ada.Strings.Fixed;  use Ada.Strings.Fixed;
with Ada.Text_IO;        use Ada.Text_IO;
with Diagnostics;

package body Dcf_Messages is

   Message_File : File_Type;

   function Letter_Of (Of_Severity : Severity) return Character is
     (case Of_Severity is
         when Warning  => 'W',
         when Error    => 'E',
         when Severe   => 'S',
         when Terminal => 'T');

   function Identifier
     (Number : Positive; Of_Severity : Severity) return String
   is
      Digits_Of : constant String := Trim (Number'Image, Both);
      Padded    : constant String :=
        (if Digits_Of'Length >= 3 then Digits_Of
         else [1 .. 3 - Digits_Of'Length => '0'] & Digits_Of);
   begin
      return "PSC" & Padded & Letter_Of (Of_Severity);
   end Identifier;

   procedure Open (This      : in out Log;
                   Kind      : Sink_Kind;
                   File_Name : String := "";
                   Reported  : When_Reported := Interleaved)
   is
   begin
      if This.Opened then
         Diagnostics.Fail
           (Messages_Error'Identity,
            "the message channel is already open; it is established once,"
            & " before any other setting is interpreted (script-command.md"
            & " section 6)");
      end if;

      if Kind in To_File | To_Both then
         if File_Name = "" then
            Diagnostics.Fail
              (Messages_Error'Identity,
               "messages= names no file, and messages to a file need one");
         end if;
         begin
            Create (Message_File, Out_File, File_Name);
         exception
            when others =>
               --  Reported on the default sink, which is the one case where a
               --  diagnostic must not trust the settings: the setting under
               --  complaint is the one that says where complaints go.
               Diagnostics.Fail
                 (Messages_Error'Identity,
                  "messages cannot be written to " & File_Name);
         end;
         This.File_Name.Append (File_Name);
      end if;

      This.Kind := Kind;
      This.Reported := Reported;
      This.Opened := True;
   end Open;

   function Join (These : String_Vectors.Vector) return String;
   function Rendered
     (Number         : Positive;
      Of_Severity    : Severity;
      Text           : String;
      Source         : String;
      Line           : Natural;
      Column         : Natural;
      Imbedded_By    : Sources;
      Open_Construct : String;
      As_Written     : String) return String;
   procedure Put_Somewhere (This : in out Log; Text : String);

   --  The imbed chain in the words section 6 gives it: innermost first, each
   --  imbedded by the next, back to the primary input.
   function Join (These : String_Vectors.Vector) return String is
      Text : String_Vectors.Vector := These;
   begin
      if Text.Is_Empty then
         return "";
      end if;
      declare
         Head : constant String := Text.First_Element;
      begin
         Text.Delete_First;
         return (if Text.Is_Empty then Head else Head & " <- " & Join (Text));
      end;
   end Join;

   --  One message, in the form section 6 settles: the identifier, the text,
   --  where, what was open, and the imbed chain where the failing source is
   --  not the primary input.
   function Rendered
     (Number         : Positive;
      Of_Severity    : Severity;
      Text           : String;
      Source         : String;
      Line           : Natural;
      Column         : Natural;
      Imbedded_By    : Sources;
      Open_Construct : String;
      As_Written     : String) return String
   is
      Where : constant String :=
        Source
        & (if Line = 0 then "" else ", line" & Line'Image)
        & (if Column = 0 then "" else ", column" & Column'Image);
      Chain : String_Vectors.Vector;
   begin
      for Outer of Imbedded_By loop
         Chain.Append (To_String (Outer));
      end loop;
      return Identifier (Number, Of_Severity) & " " & Where & ": " & Text
        & (if As_Written = "" then ""
           else " The line reads: " & As_Written & ".")
        & (if Open_Construct = "" then ""
           else " Open at that line: " & Open_Construct & ".")
        & (if Chain.Is_Empty then ""
           else " Imbedded by: " & Join (Chain) & ".");
   end Rendered;

   procedure Put_Somewhere (This : in out Log; Text : String) is
   begin
      if This.Reported = Appended or else This.Kind = Collecting then
         This.Held.Append (Text);
         return;
      end if;
      case This.Kind is
         when To_Console =>
            Put_Line (Standard_Error, Text);
         when To_File =>
            Put_Line (Message_File, Text);
         when To_Both =>
            Put_Line (Standard_Error, Text);
            Put_Line (Message_File, Text);
         when Collecting =>
            null;   --  held above
      end case;
      This.Held.Append (Text);
   end Put_Somewhere;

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
                     As_Written     : String := "")
   is
      --  Identifier, source and line, as section 6 says: a message identical
      --  in those three to one already reported is reported once, with the
      --  passes on which it occurred.
      Key : constant String :=
        Identifier (Number, Of_Severity) & '|' & Source & '|' & Line'Image;
      Pass_Text : constant String := Trim (Pass'Image, Both);
   begin
      if This.Seen.Contains (Key) then
         declare
            Passes : constant String := This.Seen.Element (Key);
         begin
            if Index (Passes, " " & Pass_Text & " ") = 0 then
               This.Seen.Include (Key, Passes & Pass_Text & " ");
            end if;
         end;
         return;
      end if;

      This.Seen.Include (Key, " " & Pass_Text & " ");
      This.Tally (Of_Severity) := This.Tally (Of_Severity) + 1;
      Put_Somewhere
        (This,
         Rendered (Number, Of_Severity, Text, Source, Line, Column,
                   Imbedded_By, Open_Construct, As_Written));
   end Report;

   function May_Continue (This : Log; Continue : Boolean) return Boolean is
   begin
      if This.Tally (Terminal) > 0 or else This.Tally (Severe) > 0 then
         return False;      --  stops either way
      elsif This.Tally (Error) > 0 then
         return Continue;   --  the one severity the option decides
      end if;
      return True;          --  a warning goes on either way
   end May_Continue;

   function Count (This : Log; Of_Severity : Severity) return Natural is
     (This.Tally (Of_Severity));

   function Highest (This : Log) return Severity is
   begin
      for Of_Severity in reverse Severity loop
         if This.Tally (Of_Severity) > 0 then
            return Of_Severity;
         end if;
      end loop;
      return Warning;
   end Highest;

   function Reported_Any (This : Log) return Boolean is
     ((for some N of This.Tally => N > 0));

   function Line_Count (This : Log) return Natural is
     (Natural (This.Held.Length));

   function Line_At (This : Log; N : Positive) return String is
     (This.Held.Element (N));

   procedure Close (This : in out Log) is
   begin
      if This.Closed then
         return;
      end if;
      This.Closed := True;

      --  What appended means: the messages are written at the end, after the
      --  document, rather than into the middle of it.
      if This.Reported = Appended and then This.Kind /= Collecting then
         for Text of This.Held loop
            case This.Kind is
               when To_Console =>
                  Put_Line (Standard_Error, Text);
               when To_File =>
                  Put_Line (Message_File, Text);
               when To_Both =>
                  Put_Line (Standard_Error, Text);
                  Put_Line (Message_File, Text);
               when Collecting =>
                  null;
            end case;
         end loop;
      end if;

      if This.Kind in To_File | To_Both and then Is_Open (Message_File) then
         Ada.Text_IO.Close (Message_File);
      end if;
   end Close;

   function Exit_Status (This : Log; Written : Boolean) return Natural is
   begin
      --  Section 7. The status says which of four things happened and the
      --  messages say what; a caller that is not a shell is given the counts
      --  instead and never parses this.
      if This.Tally (Terminal) > 0 then
         return 3;
      elsif This.Tally (Severe) > 0 or else not Written then
         return 2;
      elsif This.Tally (Error) > 0 then
         return 1;
      end if;
      return 0;
   end Exit_Status;

end Dcf_Messages;
