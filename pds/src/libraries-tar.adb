--  Libraries.Tar -- body. See archives-tar.ads.

with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Exceptions;
with Diagnostics;

package body Libraries.Tar is

   --  A tar block. The authority is the format itself (POSIX.1-2017, pax
   --  Interchange Format, "ustar Interchange Format"), not a header: tar
   --  publishes no declaration a program can include.
   Block : constant := 512;

   overriding function Kind (A : Handle) return String is ("tar");

   overriding function Cannot_Represent (A : Handle) return String is
     ("statistics, record format and length, code pages");

   function Open (Path : String) return Handle is
   begin
      return H : Handle do
         Libraries.Filed.Set_File (H, Path);
         Load (H);
      end return;
   end Open;

   --  A tar header field is octal digits, then a NUL or a space.
   function Octal (S : String; Path : String; Offset : Natural)
      return Natural
   is
      Value : Natural := 0;
      Seen  : Boolean := False;
   begin
      for C of S loop
         exit when C = Character'Val (0) or else C = ' ';
         if C not in '0' .. '7' then
            Diagnostics.Fail
              (Malformed'Identity,
               Path & ": the header at offset" & Natural'Image (Offset) &
               " has """ & S & """ where an octal number was expected");
         end if;
         Value := Value * 8 + (Character'Pos (C) - Character'Pos ('0'));
         Seen := True;
      end loop;
      if not Seen then
         return 0;
      end if;
      return Value;
   end Octal;

   function Trimmed_Name (S : String) return String is
      Last : Natural := S'Last;
   begin
      for I in S'Range loop
         if S (I) = Character'Val (0) then
            Last := I - 1;
            exit;
         end if;
      end loop;
      return Ada.Strings.Fixed.Trim (S (S'First .. Last), Ada.Strings.Both);
   end Trimmed_Name;

   --  The member name as this package reports it: the last path component,
   --  because a library's members have no directories inside them.
   function Base_Name (S : String) return String is
   begin
      for I in reverse S'Range loop
         if S (I) = '/' or else S (I) = '\' then
            return S (I + 1 .. S'Last);
         end if;
      end loop;
      return S;
   end Base_Name;

   overriding procedure Load (A : in out Handle) is
      use Ada.Streams;
      Path   : constant String := Libraries.Filed.Path (Libraries.Filed.Base (A));
      File   : Stream_IO.File_Type;
      Header : Stream_Element_Array (1 .. Block);
      Last   : Stream_Element_Offset;
      Text   : String (1 .. Block);
      Offset : Natural := 0;
   begin
      Stream_IO.Open (File, Stream_IO.In_File, Path);
      loop
         exit when Stream_IO.End_Of_File (File);
         Stream_IO.Read (File, Header, Last);
         exit when Last = 0;
         if Natural (Last) < Block then
            Diagnostics.Fail
              (Malformed'Identity,
               Path & ": the file ends after" & Natural'Image (Offset) &
               " octets, inside a header");
         end if;
         for I in 1 .. Block loop
            Text (I) := Character'Val (Header (Stream_Element_Offset (I)));
         end loop;

         --  Two zero blocks end the archive; one is enough to stop reading.
         exit when Text (1) = Character'Val (0);

         declare
            Name  : constant String  := Trimmed_Name (Text (1 .. 100));
            Size  : constant Natural := Octal (Text (125 .. 136), Path, Offset);
            Flag  : constant Character := Text (157);
            Attr  : Members.Member_Attributes := Members.No_Attributes;
            Blocks : constant Natural := (Size + Block - 1) / Block;
         begin
            --  '0' and NUL are a plain file; everything else -- directories,
            --  links, the GNU long-name blocks -- is skipped, and a format
            --  that cannot be read as members is reported rather than
            --  guessed at.
            if Flag = '0' or else Flag = Character'Val (0) then
               Attr.Octet_Length := Size;
               Libraries.Filed.Add (A, Base_Name (Name),
                    Offset + Block, Size, Attr);
            end if;
            Offset := Offset + Block + Blocks * Block;
            if Blocks > 0 then
               Stream_IO.Set_Index
                 (File, Stream_IO.Positive_Count (Offset + 1));
            end if;
         end;
      end loop;
      Stream_IO.Close (File);
   exception
      when Malformed =>
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         raise;
      when E : others =>
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         Diagnostics.Fail
           (Malformed'Identity,
            Path & ": cannot be read as a tar archive: " &
            Ada.Exceptions.Exception_Message (E));
   end Load;

end Libraries.Tar;
