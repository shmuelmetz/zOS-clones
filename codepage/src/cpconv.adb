--  cpconv.adb -- convert a file between code pages, and report a page's
--  table. The first caller of Code_Pages, and the program the test suite
--  drives (framework.md section 4.1: a package is written for the callers it
--  will have, with one caller ready).
--  Written with LLM assistance from Claude (Opus 5), 27 December 2026.
--
--  cpconv --show <page> <tabledir>
--      one line per octet: the octet, and its code point or "undefined".
--  cpconv --convert <from> <to> <tabledir> <infile> <outfile>
--      every octet translated through the two tables. A octet the source page
--      leaves undefined is written unchanged; a character the target page
--      cannot hold stops the run and names the octet, the code point and the
--      position, rather than substituting anything.

with Ada.Command_Line;
with Ada.Text_IO;
with Ada.Streams.Stream_IO;
with Code_Pages;
with Diagnostics;
use type Code_Pages.Code_Point;

procedure Cpconv is
   use Ada.Command_Line;
   use Ada.Text_IO;

   function Hex2 (B : Code_Pages.Octet) return String is
      Digits_Set : constant String := "0123456789ABCDEF";
      V : constant Natural := Natural (B);
   begin
      return [Digits_Set (V / 16 + 1), Digits_Set (V mod 16 + 1)];
   end Hex2;

   function Hex4 (C : Code_Pages.Code_Point) return String is
      Digits_Set : constant String := "0123456789ABCDEF";
      V : Natural := Natural (C);
      S : String (1 .. 4);
   begin
      for I in reverse S'Range loop
         S (I) := Digits_Set (V mod 16 + 1);
         V := V / 16;
      end loop;
      return S;
   end Hex4;

begin
   if Argument_Count >= 1 and then Argument (1) = "--show" then
      if Argument_Count /= 3 then
         Put_Line (Standard_Error, "cpconv --show <page> <tabledir>");
         Set_Exit_Status (2);
         return;
      end if;
      declare
         P : constant Code_Pages.Page_Access :=
           Code_Pages.Load (Argument (2), Argument (3));
      begin
         for B in Code_Pages.Octet'Range loop
            if Code_Pages.Is_Undefined (P.all, B) then
               Put_Line (Hex2 (B) & " undefined");
            else
               Put_Line (Hex2 (B) & " "
                         & Hex4 (Code_Pages.To_Code_Point (P.all, B)));
            end if;
         end loop;
      end;

   elsif Argument_Count >= 1 and then Argument (1) = "--convert" then
      if Argument_Count /= 6 then
         Put_Line (Standard_Error,
                   "cpconv --convert <from> <to> <tabledir> <in> <out>");
         Set_Exit_Status (2);
         return;
      end if;
      declare
         use Ada.Streams;
         From : constant Code_Pages.Page_Access :=
           Code_Pages.Load (Argument (2), Argument (4));
         To   : constant Code_Pages.Page_Access :=
           Code_Pages.Load (Argument (3), Argument (4));
         In_File, Out_File : Stream_IO.File_Type;
         Buffer : Stream_Element_Array (1 .. 1);
         Last   : Stream_Element_Offset;
         Pos    : Natural := 0;
      begin
         Stream_IO.Open (In_File, Stream_IO.In_File, Argument (5));
         Stream_IO.Create (Out_File, Stream_IO.Out_File, Argument (6));
         while not Stream_IO.End_Of_File (In_File) loop
            Stream_IO.Read (In_File, Buffer, Last);
            exit when Last < Buffer'First;
            Pos := Pos + 1;
            declare
               B : constant Code_Pages.Octet :=
                 Code_Pages.Octet (Buffer (Buffer'First));
               C : constant Code_Pages.Code_Point :=
                 Code_Pages.To_Code_Point (From.all, B);
               Result : Code_Pages.Octet;
            begin
               if C = Code_Pages.No_Code_Point then
                  Result := B;          --  undefined: carried as itself
               elsif not Code_Pages.Is_Represented (To.all, C) then
                  Put_Line (Standard_Error,
                            "cpconv: octet " & Hex2 (B) & " at offset"
                            & Natural'Image (Pos) & " of " & Argument (5)
                            & " is U+" & Hex4 (C) & " in code page "
                            & Argument (2) & ", which code page "
                            & Argument (3) & " cannot represent");
                  Stream_IO.Close (In_File);
                  Stream_IO.Close (Out_File);
                  Set_Exit_Status (1);
                  return;
               else
                  Result := Code_Pages.To_Octet (To.all, C);
               end if;
               Stream_IO.Write (Out_File,
                                Stream_Element_Array'
                                  (1 => Stream_Element (Result)));
            end;
         end loop;
         Stream_IO.Close (In_File);
         Stream_IO.Close (Out_File);
      end;

   else
      Put_Line (Standard_Error,
                "cpconv --show <page> <tabledir>");
      Put_Line (Standard_Error,
                "cpconv --convert <from> <to> <tabledir> <in> <out>");
      Set_Exit_Status (2);
   end if;

exception
   --  A command reports; it does not let the run-time print "raised
   --  CODE_PAGES.NOT_FOUND" over a user's work. Until 30 December 2026 this
   --  handler was missing, and a page that is not there ended the program
   --  that way: the test passed all the same, because an unhandled exception
   --  also exits non-zero and the run-time's line happens to carry the page
   --  name the test looked for. The first test that called Load itself saw
   --  the difference (framework.md section 8, rule 13).
   when E : Code_Pages.Not_Found | Code_Pages.Malformed
          | Code_Pages.Not_Represented =>
      Put_Line (Standard_Error, "cpconv: " & Diagnostics.Text_Of (E));
      Set_Exit_Status (1);
end Cpconv;
