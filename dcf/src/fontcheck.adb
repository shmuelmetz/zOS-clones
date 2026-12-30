--  fontcheck.adb -- report what the fonts library chain says about a font
--  (design.md section 4.2), as devcheck does for a device description.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Command_Line;  use Ada.Command_Line;
with Ada.Text_IO;       use Ada.Text_IO;
with Devices;
with Diagnostics;
with Font_Metrics;      use Font_Metrics;

procedure Fontcheck is

   procedure Usage is
   begin
      Put_Line ("fontcheck <directory> [font ...]"
                & "  |  fontcheck --cells <text>"
                & "  |  fontcheck --cells-utf8 <octets in hex>"
                & "  |  fontcheck --advance-utf8 <directory> <font> <points>"
                & " <octets in hex>"
                & "  |  fontcheck --advance <directory> <font> <points> <text>");
   end Usage;

   These : Metrics;

begin
   if Argument_Count = 0 then
      Usage;
      Set_Exit_Status (2);
      return;
   end if;

   --  The cell rule needs no font, which is why it takes none: it is the one
   --  measurement a line device needs (device-description.md section 2).
   if Argument (1) = "--cells" then
      if Argument_Count /= 2 then
         Usage;
         Set_Exit_Status (2);
         return;
      end if;
      Put_Line (Cells (Argument (2))'Image);
      return;
   end if;

   --  The same question with the text given as hex octets. It exists for the
   --  test suite: a command line on Windows is converted to the console code
   --  page between the shell and the program, so UTF-8 passed as an argument
   --  does not arrive as UTF-8, and a test of the cell rule must be able to
   --  say exactly which octets it means.
   --  One decoder for both hex forms.
   if Argument (1) in "--cells-utf8" | "--advance-utf8" then
      if (Argument (1) = "--cells-utf8" and then Argument_Count /= 2)
        or else (Argument (1) = "--advance-utf8" and then Argument_Count /= 5)
      then
         Usage;
         Set_Exit_Status (2);
         return;
      end if;
      declare
         Hex  : constant String := Argument (Argument_Count);
         Text : String (1 .. Hex'Length / 2);
      begin
         if Hex'Length mod 2 /= 0 then
            Put_Line ("fontcheck: " & Hex & " is not a whole number of"
                      & " octets");
            Set_Exit_Status (2);
            return;
         end if;
         for I in Text'Range loop
            Text (I) := Character'Val
              (Natural'Value
                 ("16#" & Hex (Hex'First + (I - 1) * 2
                               .. Hex'First + (I - 1) * 2 + 1) & "#"));
         end loop;
         if Argument (1) = "--cells-utf8" then
            Put_Line (Cells (Text)'Image);
         else
            begin
               Open (These, [1 => Devices.Dir (Argument (2))]);
               declare
                  Size : constant Measurement :=
                    (Size => Amount'Value (Argument (4)),
                     Unit => Devices.Point);
                  Wide : constant Measurement :=
                    Advance (These, Argument (3), Size, Text);
               begin
                  Put_Line ("advance" & Wide.Size'Image & " "
                            & Wide.Unit'Image);
               end;
            exception
               when E : Metrics_Error =>
                  Put_Line (Diagnostics.Text_Of (E));
                  Set_Exit_Status (1);
            end;
         end if;
      end;
      return;
   end if;

   if Argument (1) = "--advance" then
      if Argument_Count /= 5 then
         Usage;
         Set_Exit_Status (2);
         return;
      end if;
      begin
         Open (These, [1 => Devices.Dir (Argument (2))]);
         declare
            Size : constant Measurement :=
              (Size => Amount'Value (Argument (4)), Unit => Devices.Point);
            Wide : constant Measurement :=
              Advance (These, Argument (3), Size, Argument (5));
         begin
            Put_Line ("advance" & Wide.Size'Image & " " & Wide.Unit'Image);
         end;
      exception
         when E : Metrics_Error =>
            Put_Line (Diagnostics.Text_Of (E));
            Set_Exit_Status (1);
      end;
      return;
   end if;

   begin
      Open (These, [1 => Devices.Dir (Argument (1))]);
   exception
      when E : Metrics_Error =>
         Put_Line (Diagnostics.Text_Of (E));
         Set_Exit_Status (2);
         return;
   end;

   declare
      Named : constant Natural := Argument_Count - 1;
      Ten   : constant Measurement := (Size => 10.0, Unit => Devices.Point);

      procedure One (Font : String) is
      begin
         Put_Line (Font & (if Fixed_Pitch (These, Font) then " fixed"
                           else " proportional"));
         Put_Line ("  ascent at 10p " & Ascent (These, Font, Ten).Size'Image);
         Put_Line ("  descent at 10p " & Descent (These, Font, Ten).Size'Image);
         if Fixed_Pitch (These, Font) then
            Put_Line ("  one cell at 10p "
                      & Cell_Width (These, Font, Ten).Size'Image);
         end if;
         Put_Line ("  read from " & Origin (These, Font));
      exception
         when E : Metrics_Error =>
            Put_Line ("  " & Diagnostics.Text_Of (E));
            Set_Exit_Status (1);
      end One;

   begin
      if Named = 0 then
         for N in 1 .. Font_Count (These) loop
            One (Font_Name (These, N));
         end loop;
         Put_Line (Font_Count (These)'Image & " font(s)");
      else
         for I in 2 .. Argument_Count loop
            if Known (These, Argument (I)) then
               One (Argument (I));
            else
               begin
                  Put_Line (Fixed_Pitch (These, Argument (I))'Image);
               exception
                  when E : Metrics_Error =>
                     Put_Line (Diagnostics.Text_Of (E));
                     Set_Exit_Status (1);
               end;
            end if;
         end loop;
      end if;
   end;
end Fontcheck;
