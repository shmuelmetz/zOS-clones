--  Text_Files -- body. See text_files.ads.

with Ada.Directories;
with Ada.Streams.Stream_IO;
with Ada.Characters.Handling;
with Ada.Exceptions;
with File_Attributes;

package body Text_Files is

   use type Ada.Directories.File_Kind;

   function Lower (S : String) return String
     renames Ada.Characters.Handling.To_Lower;

   function Open (Path : String) return Handle is
      Simple : constant String := Ada.Directories.Simple_Name (Path);
   begin
      if not Ada.Directories.Exists (Path)
        or else Ada.Directories.Kind (Path) /= Ada.Directories.Ordinary_File
      then
         Ada.Exceptions.Raise_Exception
           (Not_A_File'Identity, Path & " is not an ordinary file");
      end if;

      return F : Handle (Path'Length, Simple'Length) do
         F.File_Path := Path;
         F.Name      := Simple;
         F.Attr      := Members.No_Attributes;
         F.Attr.Byte_Length :=
           Natural (Ada.Directories.Size (Path));

         --  Whatever the file itself knows: its code page, where the file
         --  system carries the attribute. No test for support first -- an
         --  absent attribute and a file system that holds none answer alike.
         declare
            Page : constant String :=
              File_Attributes.Read (Path, File_Attributes.Code_Page_Attribute);
         begin
            if Page'Length > 0
              and then Page'Length <= F.Attr.Page'Length
            then
               F.Attr.Page (1 .. Page'Length) := Page;
               F.Attr.Page_Length := Page'Length;
               F.Attr.Page_Origin := Members.From_Attribute;
               F.Attr.Attribute_Page (1 .. Page'Length) := Page;
               F.Attr.Attribute_Length := Page'Length;
            end if;
         exception
            when File_Attributes.Attribute_Error =>
               F.Attr.Page_Disagrees := True;   --  there, and unreadable
         end;
      end return;
   end Open;

   function Path (F : Handle) return String is (F.File_Path);

   overriding function Kind (F : Handle) return String is ("file");

   overriding function Cannot_Represent (F : Handle) return String is
     ("more than one member, statistics, record format and length" &
      (if F.Attr.Page_Length = 0 then ", code pages" else ""));

   overriding function Member_Count (F : Handle) return Natural is (1);

   overriding function Member_Name (F : Handle; Index : Positive)
      return String is
   begin
      if Index /= 1 then
         Ada.Exceptions.Raise_Exception
           (Sources.Not_Found'Identity,
            F.File_Path & " holds one member; there is no number" &
            Positive'Image (Index));
      end if;
      return F.Name;
   end Member_Name;

   overriding function Has_Member (F : Handle; Name : String)
      return Boolean is (Lower (Name) = Lower (F.Name));

   overriding function Canonical_Name (F : Handle; Name : String)
      return String is
   begin
      if not Has_Member (F, Name) then
         Ada.Exceptions.Raise_Exception
           (Sources.Not_Found'Identity,
            F.File_Path & " has no member named """ & Name & """");
      end if;
      return F.Name;
   end Canonical_Name;

   overriding function Attributes (F : Handle; Name : String)
      return Members.Member_Attributes is
   begin
      if not Has_Member (F, Name) then
         Ada.Exceptions.Raise_Exception
           (Sources.Not_Found'Identity,
            F.File_Path & " has no member named """ & Name & """");
      end if;
      return F.Attr;
   end Attributes;

   overriding function Content (F : Handle; Name : String) return String is
      use Ada.Streams;
      File : Stream_IO.File_Type;
   begin
      if not Has_Member (F, Name) then
         Ada.Exceptions.Raise_Exception
           (Sources.Not_Found'Identity,
            F.File_Path & " has no member named """ & Name & """");
      end if;
      Stream_IO.Open (File, Stream_IO.In_File, F.File_Path);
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
      when Sources.Not_Found =>
         raise;
      when others =>
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         raise;
   end Content;

end Text_Files;
