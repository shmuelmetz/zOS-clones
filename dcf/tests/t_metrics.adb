--  t_metrics.adb -- Font_Metrics, by calling it (design.md section 4.2, and
--  the cell rule of device-description.md section 2).
--
--  This replaces a test that ran fontcheck and read its output. That test had
--  to pass Hebrew as hex octets, because a command line on Windows is
--  converted to the console code page between the shell and the program --
--  which is the clearest possible sign that the process had no business being
--  in a test of a counting rule. Here the text is a literal and the routine
--  is called.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Command_Line;  use Ada.Command_Line;
with Checks;            use Checks;
with Devices;
use type Devices.Amount;   --  the operators, without the whole package:
                           --  Font_Metrics renames its types and both would
                           --  then be visible under one name
with Diagnostics;
with Font_Metrics;      use Font_Metrics;

procedure T_Metrics is

   --  The shipped library, relative to the repository root, which is where
   --  the runner starts a test program from.
   Shipped : constant Devices.Search_Path := [1 => Devices.Dir ("dcf/fonts")];

   Ten    : constant Measurement := (Size => 10.0, Unit => Devices.Point);
   Twelve : constant Measurement := (Size => 12.0, Unit => Devices.Point);

   These : Metrics;

begin
   --  The cell rule needs no font: a combining mark takes none, an East
   --  Asian W or F takes two, every other character one. Counting characters
   --  would break a line early by the number of Hebrew points, which is the
   --  whole reason the rule is written down.
   Check ("plain text is one cell a character", Cells ("abc"), 3);
   Check ("a pointed Hebrew word is as wide as its letters",
          Cells ("שָׁלוֹם"), 4);
   Check ("an ideograph takes two cells", Cells ("漢字"), 4);
   --  U+0301, combining acute, as its two UTF-8 octets.
   Check ("a combining mark alone is nothing",
          Cells (Character'Val (16#CC#) & Character'Val (16#81#)), 0);
   Check ("nothing is no cells", Cells (""), 0);

   Open (These, Shipped);
   Check ("the shipped library holds two fonts", Font_Count (These), 2);
   Check ("Courier is fixed pitch", Fixed_Pitch (These, "Courier"), True);
   Check ("Helvetica is not", Fixed_Pitch (These, "Helvetica"), False);
   Check ("a font the chain has not got is not known",
          Known (These, "Garamond"), False);

   --  Fractions of the size, so one file serves every size a document sets.
   Check ("ten-point Courier advances six points a character",
          Natural (Cell_Width (These, "Courier", Ten).Size), 6);
   Check ("and the unit is the size's",
          Cell_Width (These, "Courier", Ten).Unit'Image,
          Devices.Point'Image);
   Check ("five characters of ten-point Courier are thirty points",
          Natural (Advance (These, "Courier", Ten, "hello").Size), 30);
   Check ("the same five at twelve points are thirty-six",
          Natural (Advance (These, "Courier", Twelve, "hello").Size), 36);
   Check ("an ideograph is two cells wide in a fixed-pitch font",
          Natural (Advance (These, "Courier", Ten, "漢").Size), 12);
   Check ("a pointed Hebrew word is as wide as its letters here too",
          Natural (Advance (These, "Courier", Ten, "שָׁלוֹם").Size), 24);

   --  What &$MAXA and &$MAXD name, which nothing in this program could
   --  answer before 30 December 2026.
   Check ("ascent is answered", Natural (Ascent (These, "Courier", Ten).Size * 100.0),
          629);
   Check ("descent too", Natural (Descent (These, "Courier", Ten).Size * 100.0), 157);
   Check ("a proportional font answers them as well",
          Natural (Ascent (These, "Helvetica", Ten).Size * 100.0), 718);

   --  Refused rather than guessed. Each refusal is checked for what it says,
   --  because a user who cannot act on it is no better off than with none.
   begin
      declare
         Wide : constant Measurement :=
           Advance (These, "Helvetica", Ten, "hello");
         pragma Unreferenced (Wide);
      begin
         Failed_To_Raise ("a proportional font's advance is refused");
      end;
   exception
      when E : Metrics_Error =>
         Check_Said ("a proportional font's advance is refused",
                     Diagnostics.Text_Of (E), "are not read yet");
   end;

   begin
      declare
         One : constant Measurement := Cell_Width (These, "Helvetica", Ten);
         pragma Unreferenced (One);
      begin
         Failed_To_Raise ("a cell has no width in a proportional font");
      end;
   exception
      when E : Metrics_Error =>
         Check_Said ("a cell has no width in a proportional font",
                     Diagnostics.Text_Of (E), "which is proportional");
   end;

   begin
      declare
         Kind : constant Boolean := Fixed_Pitch (These, "Garamond");
         pragma Unreferenced (Kind);
      begin
         Failed_To_Raise ("a font with no metrics is refused");
      end;
   exception
      when E : Metrics_Error =>
         --  Two reads of one occurrence, which answered differently until
         --  30 December 2026: see diagnostics.ads on Clear.
         declare
            Said : constant String := Diagnostics.Text_Of (E);
         begin
            Check_Said ("a font with no metrics is refused", Said,
                        "has no metrics in the fonts");
            Check_Said ("and the refusal names the chain searched", Said,
                        "dcf/fonts");
         end;
   end;

   Check ("a font says which file its metrics came from",
          Origin (These, "Courier")
            (Origin (These, "Courier")'Last - 18
             .. Origin (These, "Courier")'Last),
          "Courier.fontmetrics");

   Set_Exit_Status (if Any_Failed then 1 else 0);
end T_Metrics;
