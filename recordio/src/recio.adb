--  recio.adb -- the utility the record I/O tests drive, and the first caller
--  of the service (framework.md section 4.1: a shared package is written for
--  the callers it will have).
--
--  Written with LLM assistance from Claude (Opus 5) for Seymour J. Metz
--  (Shmuel), 28 December 2026. License: MIT, with the repository.
--
--    recio --records <file> --recfm F|V|U [--lrecl <n>] [--codepage <name>]
--    recio --build <file> --recfm F|V|U --lrecl <n> --codepage <name>
--                         --from <text file>
--
--  --records reads a file as records and prints them, one to a line, as
--  "<n> <length> <text>"; without --codepage the text is printed as hex,
--  because octets without a code page are octets and this utility will not
--  guess one.

with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Streams.Stream_IO;
with Ada.Text_IO;            use Ada.Text_IO;
with Code_Pages;
with Record_IO;
with Diagnostics;

procedure Recio is

   use type Code_Pages.Page_Access;

   Standard_Error : Ada.Text_IO.File_Type renames Ada.Text_IO.Standard_Error;

   function Image (N : Natural) return String is
     (Ada.Strings.Fixed.Trim (Natural'Image (N), Ada.Strings.Both));

   procedure Usage is
   begin
      Put_Line (Standard_Error,
                "  recio --records <file> --recfm F|V|U [--lrecl <n>]" &
                " [--codepage <name>]");
      Put_Line (Standard_Error,
                "  recio --build <file> --recfm F|V|U --lrecl <n>" &
                " --codepage <name> --from <text file>");
      Ada.Command_Line.Set_Exit_Status (2);
   end Usage;

   --  Where the code page tables are. The service takes the directory from
   --  its caller rather than knowing one, so this utility is where the
   --  repository's own layout is written down.
   function Table_Directory return String is
     (if Ada.Directories.Exists ("codepage/tables") then "codepage/tables"
      elsif Ada.Directories.Exists ("../codepage/tables")
      then "../codepage/tables"
      else "../../codepage/tables");

   function Octets_Of_File (Path : String) return Record_IO.Octets is
      use type Ada.Streams.Stream_Element_Offset;
      File : Ada.Streams.Stream_IO.File_Type;
   begin
      Ada.Streams.Stream_IO.Open
        (File, Ada.Streams.Stream_IO.In_File, Path);
      declare
         Length : constant Ada.Streams.Stream_Element_Offset :=
           Ada.Streams.Stream_Element_Offset
             (Ada.Streams.Stream_IO.Size (File));
         Buffer : Ada.Streams.Stream_Element_Array (1 .. Length);
         Last   : Ada.Streams.Stream_Element_Offset;
         Result : Record_IO.Octets (1 .. Natural (Length));
      begin
         Ada.Streams.Stream_IO.Read (File, Buffer, Last);
         Ada.Streams.Stream_IO.Close (File);
         for I in 1 .. Natural (Last) loop
            Result (I) := Record_IO.Octet
              (Buffer (Ada.Streams.Stream_Element_Offset (I)));
         end loop;
         return Result (1 .. Natural (Last));
      end;
   exception
      when others =>
         if Ada.Streams.Stream_IO.Is_Open (File) then
            Ada.Streams.Stream_IO.Close (File);
         end if;
         raise;
   end Octets_Of_File;

   procedure Write_File (Path : String; Data : Record_IO.Octets) is
      use type Ada.Streams.Stream_Element_Offset;
      File : Ada.Streams.Stream_IO.File_Type;
   begin
      Ada.Streams.Stream_IO.Create
        (File, Ada.Streams.Stream_IO.Out_File, Path);
      declare
         Buffer : Ada.Streams.Stream_Element_Array
           (1 .. Ada.Streams.Stream_Element_Offset (Data'Length));
      begin
         for I in 1 .. Data'Length loop
            Buffer (Ada.Streams.Stream_Element_Offset (I)) :=
              Ada.Streams.Stream_Element (Data (Data'First + I - 1));
         end loop;
         Ada.Streams.Stream_IO.Write (File, Buffer);
      end;
      Ada.Streams.Stream_IO.Close (File);
   end Write_File;

   --  A record printed as hex, for want of a code page.
   function Hex_Of (Data : Record_IO.Octets) return String is
      Digits_16 : constant String := "0123456789ABCDEF";
      Text      : String (1 .. Data'Length * 2);
      At_Char   : Natural := 0;
   begin
      for B of Data loop
         At_Char := At_Char + 1;
         Text (At_Char) := Digits_16 (Digits_16'First + Natural (B) / 16);
         At_Char := At_Char + 1;
         Text (At_Char) := Digits_16 (Digits_16'First + Natural (B) mod 16);
      end loop;
      return Text;
   end Hex_Of;

   --  The named argument's value, or "" where it is not there.
   function Option (Name : String) return String is
   begin
      for I in 1 .. Ada.Command_Line.Argument_Count - 1 loop
         if Ada.Command_Line.Argument (I) = Name then
            return Ada.Command_Line.Argument (I + 1);
         end if;
      end loop;
      return "";
   end Option;

   function Format_Named (Text : String) return Record_IO.Format is
   begin
      --  F and FB are the same records here: blocking is how they were
      --  written to a device, and the working form has no devices.
      if Text = "F" or else Text = "FB" then
         return Record_IO.Fixed;
      elsif Text = "V" or else Text = "VB" then
         return Record_IO.Variable;
      elsif Text = "U" then
         return Record_IO.Undefined;
      else
         raise Constraint_Error
           with "the record format is F, FB, V, VB or U, not " & Text;
      end if;
   end Format_Named;

begin
   if Ada.Command_Line.Argument_Count < 2 then
      Usage;
      return;
   end if;

   declare
      Command : constant String := Ada.Command_Line.Argument (1);
      Path    : constant String := Ada.Command_Line.Argument (2);
      Recfm   : constant String := Option ("--recfm");
      Lrecl   : constant String := Option ("--lrecl");
      Page    : constant String := Option ("--codepage");
      Length  : constant Natural :=
        (if Lrecl = "" then 0 else Natural'Value (Lrecl));
      Which   : constant Record_IO.Format :=
        (if Recfm = "" then Record_IO.Undefined else Format_Named (Recfm));
      Table   : Code_Pages.Page_Access := null;
   begin
      if Recfm = "" then
         Put_Line (Standard_Error,
                   "--recfm is required: a record format is recorded, not" &
                   " guessed from the octets");
         Ada.Command_Line.Set_Exit_Status (2);
         return;
      end if;
      if Page /= "" then
         Table := Code_Pages.Load (Page, Table_Directory);
      end if;

      if Command = "--records" then
         declare
            Data : constant Record_IO.Octets := Octets_Of_File (Path);
            R    : constant Record_IO.Reader :=
              Record_IO.Open (Data, Which, Length);
         begin
            Put_Line ("records         " & Image (Record_IO.Count (R)));
            for I in 1 .. Record_IO.Count (R) loop
               declare
                  This : constant Record_IO.Octets :=
                    Record_IO.Record_Octets (R, I);
               begin
                  Put (Image (I) & " " & Image (This'Length) & " ");
                  if Table = null then
                     Put_Line (Hex_Of (This));
                  else
                     Put_Line (Record_IO.Text (Table, This));
                  end if;
               end;
            end loop;
         end;

      elsif Command = "--build" then
         --  Each line of the text file becomes one record: the lines are the
         --  caller's, and what this service does with them is make records.
         declare
            From : constant String := Option ("--from");
            Text : constant Record_IO.Octets := Octets_Of_File (From);
            Body_Text : String (1 .. Text'Length);
            Count : Natural := 0;
         begin
            if From = "" or else Table = null then
               Put_Line (Standard_Error,
                         "--build needs --from and --codepage: records are" &
                         " octets in a code page, and this utility will not" &
                         " choose one");
               Ada.Command_Line.Set_Exit_Status (2);
               return;
            end if;
            for I in 1 .. Text'Length loop
               Body_Text (I) := Character'Val (Natural (Text (Text'First + I - 1)));
            end loop;

            --  Split on line ends, which is a text file's structure, and
            --  then forget them: a record carries no line end. The records
            --  go to the service as their octets one after another with
            --  their sizes beside them, which needs no pointers.
            declare
               Items : Record_IO.Octets (1 .. Body_Text'Length);
               Sizes : Record_IO.Lengths (1 .. Body_Text'Length + 1) :=
                 [others => 0];
               Next  : Natural := 0;
               First : Positive := 1;

               procedure Take (Upto : Natural) is
                  --  The line is text, and a record is octets in a code
                  --  page: the conversion goes through the service, never
                  --  by taking the character's own number for an octet.
                  This : constant Record_IO.Octets :=
                    Record_IO.Octets_Of (Table, Body_Text (First .. Upto));
               begin
                  Count := Count + 1;
                  Sizes (Count) := This'Length;
                  for B of This loop
                     Next := Next + 1;
                     Items (Next) := B;
                  end loop;
               end Take;

            begin
               for I in Body_Text'Range loop
                  if Body_Text (I) = Character'Val (10) then
                     Take ((if I > First
                              and then Body_Text (I - 1) = Character'Val (13)
                            then I - 2 else I - 1));
                     First := I + 1;
                  end if;
               end loop;
               if First <= Body_Text'Last then
                  Take (Body_Text'Last);
               end if;

               Write_File
                 (Path,
                  Record_IO.Build
                    (Items (1 .. Next), Sizes (1 .. Count), Which, Length,
                     Record_IO.Space_In (Table)));
               Put_Line ("wrote" & Natural'Image (Count) & " records");
            end;
         end;

      else
         Usage;
      end if;
   end;

exception
   when E : others =>
      --  The command's own name in front, not the exception's. A user
      --  reading "ADA.IO_EXCEPTIONS.NAME_ERROR: ..." has been told which Ada
      --  unit declared the exception, which is no part of what went wrong,
      --  and PERSONAL-RULES.md asks a message to describe the error rather
      --  than the machinery (changed 30 December 2026, with the suite that
      --  checks a command reports in its own voice).
      Put_Line (Standard_Error, "recio: " & Diagnostics.Text_Of (E));
      Ada.Command_Line.Set_Exit_Status (1);
end Recio;
