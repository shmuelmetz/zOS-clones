--  Streams -- body. See streams.ads.

with Ada.Directories;
with Ada.Streams.Stream_IO;
with Ada.Exceptions;
with File_Attributes;

package body Streams is

   use type Ada.Directories.File_Kind;

   function Open (Path : String) return Stream is
      Simple : constant String := Ada.Directories.Simple_Name (Path);
   begin
      if not Ada.Directories.Exists (Path) then
         Ada.Exceptions.Raise_Exception
           (Not_A_Stream'Identity, Path & " does not exist");
      elsif Ada.Directories.Kind (Path) /= Ada.Directories.Ordinary_File then
         Ada.Exceptions.Raise_Exception
           (Not_A_Stream'Identity,
            Path & " is a " &
            Ada.Directories.File_Kind'Image (Ada.Directories.Kind (Path)) &
            ", not an ordinary file");
      end if;

      return S : Stream (Path'Length, Simple'Length) do
         S.File_Path := Path;
         S.Base_Name := Simple;
         S.Attr      := Members.No_Attributes;
         S.Attr.Byte_Length := Natural (Ada.Directories.Size (Path));

         --  Whatever the stream itself knows: its code page, where the file
         --  system carries the attribute. No test for support first -- an
         --  absent attribute and a file system that holds none answer alike.
         declare
            Page : constant String :=
              File_Attributes.Read (Path, File_Attributes.Code_Page_Attribute);
         begin
            if Page'Length > 0 and then Page'Length <= S.Attr.Page'Length then
               S.Attr.Page (1 .. Page'Length) := Page;
               S.Attr.Page_Length := Page'Length;
               S.Attr.Page_Origin := Members.From_Attribute;
               S.Attr.Attribute_Page (1 .. Page'Length) := Page;
               S.Attr.Attribute_Length := Page'Length;
            end if;
         exception
            when File_Attributes.Attribute_Error =>
               S.Attr.Page_Disagrees := True;   --  there, and unreadable
         end;
      end return;
   end Open;

   function Kind (S : Stream) return String is ("stream");

   function Cannot_Represent (S : Stream) return String is
     ("statistics, record format and length" &
      (if S.Attr.Page_Length = 0 then ", code pages" else ""));

   function Path (S : Stream) return String is (S.File_Path);

   function Name (S : Stream) return String is (S.Base_Name);

   function Attributes (S : Stream) return Members.Member_Attributes is
     (S.Attr);

   function Content (S : Stream) return String is
      use Ada.Streams;
      File : Stream_IO.File_Type;
   begin
      Stream_IO.Open (File, Stream_IO.In_File, S.File_Path);
      declare
         Length : constant Natural := Natural (Stream_IO.Size (File));
         Buffer : Stream_Element_Array (1 .. Stream_Element_Offset (Length));
         Last   : Stream_Element_Offset;
         Text   : String (1 .. Length);
      begin
         if Length = 0 then
            Stream_IO.Close (File);
            return "";
         end if;
         Stream_IO.Read (File, Buffer, Last);
         Stream_IO.Close (File);
         for I in 1 .. Natural (Last) loop
            Text (I) := Character'Val (Buffer (Stream_Element_Offset (I)));
         end loop;
         return Text (1 .. Natural (Last));
      end;
   exception
      when others =>
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         raise;
   end Content;

end Streams;
