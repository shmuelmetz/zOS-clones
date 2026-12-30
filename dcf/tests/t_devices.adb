--  t_devices.adb -- the device descriptions we ship, the refusals of
--  dcf/device-description.md section 4, the library chain of section 3, and
--  the formatter's typed questions of design.md section 4.1, by calling
--  Devices rather than running devcheck (framework.md section 8, rule 13).
--
--  The shipped descriptions are read as they stand, so that a file edited
--  without its specification is a failing test and not a surprise in a
--  formatter. The refusals are checked against descriptions written here,
--  each wrong in one way, because a refusal nobody has seen fire is a
--  comment.
--
--  Three cases are mistakes that were made and corrected on 29 December
--  2026: a 1403 given a newline character, a 1403 that inherited a bs from
--  its base, and -- the correction's own error -- a line feed beside a
--  carriage control byte, which is an ordinary ANSI print file and was
--  briefly refused.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Directories;        use Ada.Directories;
with Ada.Command_Line;       use Ada.Command_Line;
with Ada.Strings.Unbounded;  use Ada.Strings.Unbounded;
with Ada.Text_IO;            use Ada.Text_IO;
with Checks;                 use Checks;
with Device_Default;
with Devices;                use Devices;
with Diagnostics;

procedure T_Devices is

   Shipped : constant Search_Path := [1 => Dir ("dcf/devices")];

   --  Descriptions written for one case each. They are written to a
   --  directory of their own and read back through the same reader a
   --  formatter uses; the file is the interface the specification describes,
   --  so a test of what a file may say writes a file.
   --  Compose takes a simple name, not a path, so the directory is built a
   --  component at a time -- and under the build tree, since nothing a test
   --  writes is committed.
   Work : constant String :=
     Compose (Compose (Compose (Compose (Current_Directory, "build"), "dcf"),
                       "tests"),
              "descriptions");

   Good : constant String :=
     "class = line" & ASCII.LF
     & "lines-inch = 6" & ASCII.LF
     & "page-width = 8.5i" & ASCII.LF
     & "page-length = 11i" & ASCII.LF
     & "line-length = 80c" & ASCII.LF
     & "bind = 0i" & ASCII.LF
     & "top = 0i" & ASCII.LF
     & "bottom = 0i" & ASCII.LF
     & "left = 0i" & ASCII.LF
     & "right = 0i" & ASCII.LF
     & "direction = ltr" & ASCII.LF
     & "reorder = no" & ASCII.LF
     & "code-page = 8859-1" & ASCII.LF
     & "nl = lf" & ASCII.LF
     & "carriage-control = none" & ASCII.LF
     & "bs = destructive" & ASCII.LF;

   Page : constant String :=
     "class = page" & ASCII.LF
     & "lines-inch = 6" & ASCII.LF
     & "page-width = 8.5i" & ASCII.LF
     & "page-length = 11i" & ASCII.LF
     & "bind = 0i" & ASCII.LF
     & "top = 1i" & ASCII.LF
     & "bottom = 1i" & ASCII.LF
     & "left = 1i" & ASCII.LF
     & "right = 1i" & ASCII.LF
     & "columns = 1" & ASCII.LF
     & "rotation = 0" & ASCII.LF
     & "direction = ltr" & ASCII.LF
     & "fonts = Courier" & ASCII.LF
     & "reorder = yes" & ASCII.LF;

   procedure Write_Description (Where : String; Name : String; Text : String)
   is
      File : File_Type;
   begin
      Create (File, Out_File, Compose (Where, Name, "dev"));
      Put (File, Text);
      Close (File);
   end Write_Description;

   --  The text with one field's line replaced, or removed where To is empty:
   --  a case differs from Good in one field and says so in one line here.
   function Changed (Text, Field, To : String) return String is
      Result : Unbounded_String;
      First  : Positive := Text'First;
   begin
      while First <= Text'Last loop
         declare
            Stop : Natural := First;
         begin
            while Stop <= Text'Last and then Text (Stop) /= ASCII.LF loop
               Stop := Stop + 1;
            end loop;
            declare
               Line : constant String := Text (First .. Stop - 1);
               Head : constant Natural :=
                 (if Line'Length >= Field'Length
                  then Line'First + Field'Length - 1 else 0);
            begin
               if Head /= 0 and then Line (Line'First .. Head) = Field then
                  if To /= "" then
                     Append (Result, To & ASCII.LF);
                  end if;
               else
                  Append (Result, Line & ASCII.LF);
               end if;
            end;
            First := Stop + 1;
         end;
      end loop;
      return To_String (Result);
   end Changed;

   --  What a description is refused for, or "" where it is not refused. The
   --  refusals come back in the description rather than as an exception
   --  (Read, not Load), because a description wrong in six ways is reported
   --  once.
   function Refusal_For (Name : String; Path : Search_Path) return String is
      D : Description;
   begin
      Read (D, Name, Path);
      if Refusal_Count (D) = 0 then
         return "";
      end if;
      declare
         All_Of_It : Unbounded_String;
      begin
         for I in 1 .. Refusal_Count (D) loop
            Append (All_Of_It, Refusal (D, I) & " ");
         end loop;
         return To_String (All_Of_It);
      end;
   end Refusal_For;

   Here : constant Search_Path := [1 => Dir (Work)];

begin
   if Exists (Work) then
      Delete_Tree (Work);
   end if;
   Create_Path (Work);

   --  What we ship, as it stands.
   Check ("the shipped 1403 passes", Refusal_For ("1403", Shipped), "");
   Check ("the shipped text passes", Refusal_For ("text", Shipped), "");
   Check ("the shipped terminal passes", Refusal_For ("terminal", Shipped), "");
   Check ("the shipped letter passes", Refusal_For ("letter", Shipped), "");
   Check ("the shipped a4 passes", Refusal_For ("a4", Shipped), "");
   Check ("the platform's default is a description we ship",
          Refusal_For (Device_Default.Name, Shipped), "");

   --  What a field inherited remembers.
   declare
      D : Description;
   begin
      Load (D, "1403", Shipped);
      Check_Said ("an inherited field names the file it came from",
                  Origin (D, "left"), "base-line.dev");
      Check_Said ("a stated field names its own file",
                  Origin (D, "line-length"), "1403.dev");
      Check ("the chain is the device and then its base", Chain (D),
             "1403 -> base-line");

      --  The formatter's questions, typed (design.md section 4.1).
      Check ("a line device says so", Class_Of (D)'Image,
             Device_Class'Image (Devices.Line));
      Check ("a measurement carries its unit",
             Measure (D, "page-width").Unit'Image,
             Unit_Kind'Image (Inch));
      Check ("and its size", Natural (Measure (D, "page-width").Size * 10),
             132);
      Check ("a width in cells comes back in cells",
             Measure (D, "line-length").Unit'Image,
             Unit_Kind'Image (Cell));
      Check ("a count is a number", Count_Of (D, "lines-inch"), 6);
      Check ("reorder is a boolean", May_Reorder (D), False);
   end;

   declare
      D : Description;
   begin
      Load (D, "letter", Shipped);
      Check ("a page device says so", Class_Of (D)'Image,
             Device_Class'Image (Devices.Page));
      Check ("a page device lists its fonts", Fonts (D)'Length, 3);
      Check ("in the order the document's font numbers take",
             To_String (Fonts (D) (1)), "Times-Roman");
   end;

   --  A field the formatter asks for and the description does not state is a
   --  mistake to report, never a value to invent.
   declare
      D : Description;
   begin
      Load (D, "1403", Shipped);
      declare
         Wide : constant Measurement := Measure (D, "columns");
         pragma Unreferenced (Wide);
      begin
         Failed_To_Raise ("asking for a field not stated is refused");
      end;
   exception
      when E : Devices.Device_Error =>
         declare
            Said : constant String := Diagnostics.Text_Of (E);
         begin
            Check_Said ("asking for a field not stated is refused", Said,
                        "does not state it");
            Check_Said ("and the refusal names the chain read", Said,
                        "1403 -> base-line");
         end;
   end;

   --  One field wrong at a time.
   Write_Description (Work, "good", Good);
   Check ("a complete line device passes", Refusal_For ("good", Here), "");

   --  Overprinting is done one way: a control byte and a backspace together
   --  is the description saying it twice and differently. A line feed beside
   --  a control byte is no conflict at all -- an ANSI print file on a
   --  byte-stream system is exactly that (Shmuel, 29 December 2026: "an
   --  output stream to a printer is still going to a file").
   Write_Description
     (Work, "both",
      Changed (Good, "carriage-control", "carriage-control = ansi"));
   Check_Said ("bs beside a carriage control is refused",
               Refusal_For ("both", Here), "two ways to overprint");

   Write_Description
     (Work, "asa",
      Changed (Changed (Good, "carriage-control", "carriage-control = ansi"),
               "bs", ""));
   Check ("a line feed with a control byte passes",
          Refusal_For ("asa", Here), "");

   Write_Description
     (Work, "recs",
      Changed (Changed (Changed (Good, "carriage-control",
                                 "carriage-control = machine"),
                        "bs", ""),
               "nl", "nl = record"));
   Check ("records with a control byte pass", Refusal_For ("recs", Here), "");

   Write_Description (Work, "neither", Changed (Good, "bs", ""));
   Check_Said ("a line device that states neither is refused",
               Refusal_For ("neither", Here), "bs is required");

   --  nl = nl is EBCDIC X'15', which is an EBCDIC file's line end and the
   --  data stream of some SNA and 3270 devices (Shmuel, 29 December 2026).
   Write_Description (Work, "ebcdic", Changed (Good, "nl", "nl = nl"));
   Check_Said ("nl = nl with an ASCII code page is refused",
               Refusal_For ("ebcdic", Here), "not EBCDIC");

   Write_Description
     (Work, "ebcok",
      Changed (Changed (Good, "nl", "nl = nl"), "code-page",
               "code-page = 037"));
   Check ("nl = nl with 037 passes", Refusal_For ("ebcok", Here), "");

   Write_Description
     (Work, "bare", Changed (Good, "page-width", "page-width = 8.5"));
   Check_Said ("a measurement without a unit is refused",
               Refusal_For ("bare", Here), "carries no unit");

   Write_Description
     (Work, "cells", Changed (Page, "page-width", "page-width = 80c"));
   Check_Said ("a width in cells on a page device is refused",
               Refusal_For ("cells", Here), "character cells");

   --  code-page is of a line device and of a renderer that paginates for
   --  itself, not of a page device: a PDF renderer writes glyphs encoded by
   --  their font, so there is no page its text is written in.
   Write_Description (Work, "pagecp", Page & "code-page = 8859-1" & ASCII.LF);
   Check_Said ("code-page on a page device is refused",
               Refusal_For ("pagecp", Here), "not a field of a page device");

   Write_Description
     (Work, "emptyfont",
      Changed (Page, "fonts", "fonts = Courier, , Helvetica"));
   Check_Said ("an empty name in a font list is refused",
               Refusal_For ("emptyfont", Here), "empty name");

   Write_Description (Work, "unknown", Good & "colour = blue" & ASCII.LF);
   Check_Said ("an unknown field is refused",
               Refusal_For ("unknown", Here), "not a field of any device");

   Write_Description (Work, "colsonline", Good & "columns = 2" & ASCII.LF);
   Check_Said ("a page field on a line device is refused",
               Refusal_For ("colsonline", Here),
               "not a field of a line device");

   Write_Description (Work, "loopa", "class = line" & ASCII.LF
                      & "like = loopb" & ASCII.LF);
   Write_Description (Work, "loopb", "class = line" & ASCII.LF
                      & "like = loopa" & ASCII.LF);
   Check_Said ("a like cycle is refused", Refusal_For ("loopa", Here),
               "is a cycle");

   Check_Said ("a description the chain has not got is refused",
               Refusal_For ("nosuch", Here), "nosuch");

   --  The chain: a site's own description in front of the shipped one, which
   --  is what a chain is for. The first part holding a name wins, and a
   --  later part holding it is shadowed and said to be -- never refused, and
   --  never silent.
   declare
      Site  : constant String := Compose (Work, "site");
      Both  : constant Search_Path := [Dir (Site), Dir ("dcf/devices")];
      D     : Description;
   begin
      Create_Path (Site);
      Write_Description
        (Site, "1403",
         "class = line" & ASCII.LF & "like = base-line" & ASCII.LF
         & "lines-inch = 8" & ASCII.LF & "page-width = 13.2i" & ASCII.LF
         & "page-length = 11i" & ASCII.LF & "line-length = 132c" & ASCII.LF
         & "bind = 0i" & ASCII.LF & "top = 0i" & ASCII.LF
         & "bottom = 0i" & ASCII.LF & "left = 0i" & ASCII.LF
         & "right = 0i" & ASCII.LF & "direction = ltr" & ASCII.LF
         & "reorder = no" & ASCII.LF & "code-page = 037" & ASCII.LF
         & "nl = lf" & ASCII.LF & "carriage-control = ansi" & ASCII.LF);

      Load (D, "1403", Both);
      Check ("a chain takes the first part holding the name",
             Count_Of (D, "lines-inch"), 8);
      Check ("a shadowed description is not refused", Refusal_Count (D), 0);
      Check ("the shadowing is reported", Shadowing_Count (D), 1);
      Check_Said ("and names both files", Shadowing (D, 1), "is shadowed by");
      --  The site's description is like base-line, which only the shipped
      --  part holds, so resolving it at all is the claim: a description in
      --  one part of a chain may be like one in another, which is how a shop
      --  overrides two fields and inherits the rest.
      Check ("a base is found in another part of the chain", Chain (D),
             "1403 -> base-line");
   end;

   Set_Exit_Status (if Any_Failed then 1 else 0);
end T_Devices;
