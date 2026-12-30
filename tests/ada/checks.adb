--  checks.adb -- the body of Checks. See the specification for why a test
--  calls a routine instead of running a command.

with Ada.Strings;        use Ada.Strings;
with Ada.Strings.Fixed;  use Ada.Strings.Fixed;
with Ada.Text_IO;        use Ada.Text_IO;

package body Checks is

   Failures : Natural := 0;

   procedure Report (What : String; Got, Want : String; Passed : Boolean);

   procedure Report (What : String; Got, Want : String; Passed : Boolean) is
   begin
      if Passed then
         Put_Line ("ok " & What);
      else
         Failures := Failures + 1;
         Put_Line ("FAIL " & What & " -- got " & Got & ", wanted " & Want);
      end if;
   end Report;

   procedure Check (What : String; Got, Want : String) is
   begin
      Report (What, """" & Got & """", """" & Want & """", Got = Want);
   end Check;

   procedure Check (What : String; Got, Want : Natural) is
   begin
      Report (What, Trim (Got'Image, Both), Trim (Want'Image, Both),
              Got = Want);
   end Check;

   procedure Check (What : String; Got, Want : Boolean) is
   begin
      Report (What, Got'Image, Want'Image, Got = Want);
   end Check;

   procedure Check_Said (What : String; Text : String; Holds : String) is
   begin
      Report (What, """" & Text & """", "a text holding """ & Holds & """",
              Index (Text, Holds) /= 0);
   end Check_Said;

   procedure Failed_To_Raise (What : String) is
   begin
      Failures := Failures + 1;
      Put_Line ("FAIL " & What & " -- got no refusal, wanted one");
   end Failed_To_Raise;

   function Any_Failed return Boolean is (Failures > 0);

end Checks;
