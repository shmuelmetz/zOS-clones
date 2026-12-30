--  font_metrics.adb -- the body of Font_Metrics. See the specification for
--  whose question this is and why Advance takes a run.

with Ada.Directories;       use Ada.Directories;
with Ada.Strings;           use Ada.Strings;
with Ada.Strings.Fixed;  use Ada.Strings.Fixed;
with Ada.Text_IO;        use Ada.Text_IO;
with Diagnostics;

package body Font_Metrics is

   Suffix : constant String := ".fontmetrics";

   --  A metrics file is written as a device description is, because a reader
   --  who has learnt one has learnt the other: name = value, # to end of line
   --  a comment, nothing defaulted.
   --
   --    pitch   = fixed | proportional
   --    advance = <fraction of the size>      -- fixed pitch only
   --    ascent  = <fraction of the size>
   --    descent = <fraction of the size>
   --
   --  Fractions of the size, so that one file serves every size the document
   --  sets: a 10-point Courier advances 6 points and a 12-point Courier 7.2,
   --  from the one number 0.6.

   function Field_Of (Line : String; Name : out String; Last : out Natural)
                      return Boolean;

   function Field_Of (Line : String; Name : out String; Last : out Natural)
                      return Boolean
   is
      Hash : constant Natural := Index (Line, "#");
      Text : constant String :=
        Trim ((if Hash = 0 then Line else Line (Line'First .. Hash - 1)), Both);
      Equals : constant Natural := Index (Text, "=");
   begin
      Last := 0;
      if Text = "" or else Equals = 0 then
         return False;
      end if;
      declare
         Key : constant String := Trim (Text (Text'First .. Equals - 1), Both);
      begin
         if Key'Length > Name'Length then
            return False;
         end if;
         Name (Name'First .. Name'First + Key'Length - 1) := Key;
         Last := Name'First + Key'Length - 1;
      end;
      return True;
   end Field_Of;

   function Value_Of (Line : String) return String is
      Hash : constant Natural := Index (Line, "#");
      Text : constant String :=
        Trim ((if Hash = 0 then Line else Line (Line'First .. Hash - 1)), Both);
      Equals : constant Natural := Index (Text, "=");
   begin
      return Trim (Text (Equals + 1 .. Text'Last), Both);
   end Value_Of;

   procedure Open (These : out Metrics; Chain : Devices.Search_Path) is
      Searched : Unbounded_String;
   begin
      for Part of Chain loop
         declare
            Dir : constant String := To_String (Part);
            Search : Ada.Directories.Search_Type;
            Item   : Ada.Directories.Directory_Entry_Type;
         begin
            if Ada.Directories.Exists (Dir)
              and then Ada.Directories.Kind (Dir) = Directory
            then
               Ada.Directories.Start_Search (Search, Dir, "*" & Suffix);
               while Ada.Directories.More_Entries (Search) loop
                  Ada.Directories.Get_Next_Entry (Search, Item);
                  declare
                     Simple : constant String :=
                       Ada.Directories.Simple_Name (Item);
                     Font : constant String :=
                       Simple (Simple'First .. Simple'Last - Suffix'Length);
                     Path : constant String := Ada.Directories.Full_Name (Item);
                     File  : File_Type;
                     Facts : Font_Facts;
                  begin
                     --  The first part of the chain holding a font wins, as
                     --  it does for a device description.
                     if not These.Fonts.Contains (Font) then
                        Open (File, In_File, Path);
                        while not End_Of_File (File) loop
                           declare
                              Line : constant String := Get_Line (File);
                              Name : String (1 .. 32);
                              Last : Natural;
                           begin
                              if Field_Of (Line, Name, Last) then
                                 declare
                                    Key   : constant String := Name (1 .. Last);
                                    Value : constant String := Value_Of (Line);
                                 begin
                                    if Key = "pitch" then
                                       Facts.Fixed := Value = "fixed";
                                    elsif Key = "advance" then
                                       Facts.One_Cell := Amount'Value (Value);
                                    elsif Key = "ascent" then
                                       Facts.Ascent_Part := Amount'Value (Value);
                                    elsif Key = "descent" then
                                       Facts.Descent_Part :=
                                         Amount'Value (Value);
                                    else
                                       Close (File);
                                       Diagnostics.Fail
                                         (Metrics_Error'Identity,
                                          Key & " is not a field of a font's"
                                          & " metrics; the file is " & Path);
                                    end if;
                                 end;
                              end if;
                           end;
                        end loop;
                        Close (File);
                        Facts.Read_From := To_Unbounded_String (Path);
                        These.Fonts.Include (Font, Facts);
                     end if;
                  end;
               end loop;
               Ada.Directories.End_Search (Search);
            end if;
            if Searched /= Null_Unbounded_String then
               Append (Searched, ", ");
            end if;
            Append (Searched, Dir);
         end;
      end loop;
      These.Chain := (if Searched = Null_Unbounded_String
                      then To_Unbounded_String ("(no library)")
                      else Searched);
      These.Opened := True;
   end Open;

   procedure Want (These : Metrics; Font : String) is
   begin
      if not These.Fonts.Contains (Font) then
         Diagnostics.Fail
           (Metrics_Error'Identity,
            "the font " & Font & " has no metrics in the fonts library chain,"
            & " which is: " & To_String (These.Chain)
            & ". A font whose metrics are not read is a font this program"
            & " cannot set, and another font's numbers would lay out a"
            & " document that cannot be printed");
      end if;
   end Want;

   function Known (These : Metrics; Font : String) return Boolean is
     (These.Fonts.Contains (Font));

   function Fixed_Pitch (These : Metrics; Font : String) return Boolean is
   begin
      Want (These, Font);
      return These.Fonts.Element (Font).Fixed;
   end Fixed_Pitch;

   --  The cell rule of device-description.md section 2, over UTF-8. The
   --  ranges below are those this program decides for itself; the whole
   --  answer is the Unicode character database's, through ICU4C
   --  (framework.md section 3.1), and this is replaced by a call to it when
   --  ICU is linked. What is covered is written out rather than implied, so
   --  that a reader can see which characters are answered from a table here
   --  and which will change when ICU arrives.
   function Cells (Of_Text : String) return Natural is
      Count : Natural := 0;
      I     : Positive := Of_Text'First;

      function Code_Point (At_Index : in out Positive) return Natural is
         Lead : constant Natural := Character'Pos (Of_Text (At_Index));

         function Trailing (How_Many : Positive; From : Natural) return Natural
         is
            Value : Natural := From;
         begin
            for N in 1 .. How_Many loop
               exit when At_Index + N > Of_Text'Last;
               Value := Value * 64
                 + (Character'Pos (Of_Text (At_Index + N)) mod 64);
            end loop;
            At_Index := At_Index + How_Many;
            return Value;
         end Trailing;

      begin
         if Lead < 16#80# then
            return Lead;
         elsif Lead < 16#E0# then
            return Trailing (1, Lead mod 32);
         elsif Lead < 16#F0# then
            return Trailing (2, Lead mod 16);
         else
            return Trailing (3, Lead mod 8);
         end if;
      end Code_Point;

   begin
      while I <= Of_Text'Last loop
         declare
            Point : constant Natural := Code_Point (I);
         begin
            if Point in 16#0300# .. 16#036F#        --  combining diacriticals
              or else Point in 16#0591# .. 16#05BD#  --  Hebrew points
              or else Point in 16#05BF# .. 16#05C7#  --  and cantillation
              or else Point in 16#064B# .. 16#065F#  --  Arabic marks
              or else Point in 16#0670# .. 16#0670#
              or else Point in 16#20D0# .. 16#20F0#  --  combining symbols
              or else Point in 16#FE20# .. 16#FE2F#  --  half marks
            then
               null;                                 --  a mark takes none
            elsif Point in 16#1100# .. 16#115F#       --  Hangul Jamo
              or else Point in 16#2E80# .. 16#A4CF#   --  CJK and kin
              or else Point in 16#AC00# .. 16#D7A3#   --  Hangul syllables
              or else Point in 16#F900# .. 16#FAFF#   --  compatibility ideo.
              or else Point in 16#FE30# .. 16#FE6F#   --  compatibility forms
              or else Point in 16#FF00# .. 16#FF60#   --  fullwidth forms
              or else Point in 16#FFE0# .. 16#FFE6#
              or else Point in 16#20000# .. 16#3FFFD# --  further ideographs
            then
               Count := Count + 2;                    --  W or F takes two
            else
               Count := Count + 1;
            end if;
         end;
         I := I + 1;
      end loop;
      return Count;
   end Cells;

   function Advance (These   : Metrics;
                     Font    : String;
                     Size    : Measurement;
                     Of_Text : String) return Measurement
   is
      Facts : Font_Facts;
   begin
      Want (These, Font);
      Facts := These.Fonts.Element (Font);
      if not Facts.Fixed then
         --  The interface expresses a proportional font; the data behind it
         --  is the open question of design.md section 5, item 3. Refused
         --  rather than guessed: a width invented here is a line laid out
         --  wrongly and no diagnostic anywhere.
         Diagnostics.Fail
           (Metrics_Error'Identity,
            "the font " & Font & " is proportional, and the advances of a"
            & " proportional font are not read yet (design.md section 5, item"
            & " 3). Its metrics are " & To_String (These.Fonts.Element (Font).Read_From));
      end if;
      --  Cells and not characters, so that a pointed Hebrew word is as wide
      --  as its letters and an ideograph is two cells wide, which is the
      --  specification's own rule (device-description.md section 2).
      declare
         Wide : constant Natural := Cells (Of_Text);
      begin
         return (Size => Amount (Amount (Amount (Wide) * Facts.One_Cell)
                                 * Size.Size),
                 Unit => Size.Unit);
      end;
   end Advance;

   function Ascent (These : Metrics; Font : String; Size : Measurement)
                    return Measurement is
   begin
      Want (These, Font);
      return (Size => Amount (These.Fonts.Element (Font).Ascent_Part
                              * Size.Size),
              Unit => Size.Unit);
   end Ascent;

   function Descent (These : Metrics; Font : String; Size : Measurement)
                     return Measurement is
   begin
      Want (These, Font);
      return (Size => Amount (These.Fonts.Element (Font).Descent_Part
                              * Size.Size),
              Unit => Size.Unit);
   end Descent;

   function Cell_Width (These : Metrics; Font : String; Size : Measurement)
                        return Measurement is
   begin
      Want (These, Font);
      if not These.Fonts.Element (Font).Fixed then
         Diagnostics.Fail
           (Metrics_Error'Identity,
            "a cell has no width in " & Font & ", which is proportional: a"
            & " measurement in cells becomes a length only where a"
            & " fixed-pitch font says what one cell is wide (design.md"
            & " section 4.2)");
      end if;
      return (Size => Amount (These.Fonts.Element (Font).One_Cell
                              * Size.Size),
              Unit => Size.Unit);
   end Cell_Width;

   function Font_Count (These : Metrics) return Natural is
     (Natural (These.Fonts.Length));

   function Font_Name (These : Metrics; N : Positive) return String is
      Seen : Natural := 0;
   begin
      for Position in These.Fonts.Iterate loop
         Seen := Seen + 1;
         if Seen = N then
            return Font_Maps.Key (Position);
         end if;
      end loop;
      return "";
   end Font_Name;

   function Origin (These : Metrics; Font : String) return String is
   begin
      Want (These, Font);
      return To_String (These.Fonts.Element (Font).Read_From);
   end Origin;

end Font_Metrics;
