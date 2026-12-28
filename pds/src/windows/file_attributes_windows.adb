--  File_Attributes -- Windows body. See the specification for what this is.
--
--  Windows has no extended attributes in the POSIX sense; what it has on NTFS
--  is alternate data streams, named "file:stream", and they serve the same
--  purpose here: they travel with the file on an NTFS volume and are lost
--  when it is copied to FAT32 or exFAT, mailed, or put in a zip -- which is
--  exactly why the directory entry file, not this, is the store.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Ada.Text_IO;
with Ada.Characters.Handling;
with Ada.Strings.Fixed;
with Ada.Exceptions;
with Diagnostics;

package body File_Attributes is

   function Stream_Name (Path, Name : String) return String is
     (Path & ":" & Name);


   function Read (Path, Name : String) return String is
      use Ada.Text_IO;
      File : File_Type;
   begin
      Open (File, In_File, Stream_Name (Path, Name));
      declare
         Value : constant String :=
           (if End_Of_File (File) then "" else Get_Line (File));
      begin
         Close (File);
         return Ada.Characters.Handling.To_Upper
                  (Ada.Strings.Fixed.Trim (Value, Ada.Strings.Both));
      end;
   exception
      when Name_Error | Use_Error =>
         --  No such stream, or a file system that has none.
         if Is_Open (File) then
            Close (File);
         end if;
         return "";
      when E : others =>
         if Is_Open (File) then
            Close (File);
         end if;
         Diagnostics.Fail
           (Attribute_Error'Identity,
            Path & ": cannot read the " & Name & " stream: " &
            Ada.Exceptions.Exception_Message (E));
   end Read;

   procedure Write
     (Path, Name, Value : String; Written : out Boolean)
   is
      use Ada.Text_IO;
      File : File_Type;
   begin
      Written := False;
      Create (File, Out_File, Stream_Name (Path, Name));
      Put_Line (File, Value);
      Close (File);
      Written := True;
   exception
      when Name_Error | Use_Error =>
         if Is_Open (File) then
            Close (File);
         end if;
         Written := False;   --  no streams here; the entry file still holds it
   end Write;

end File_Attributes;
