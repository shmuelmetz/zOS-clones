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
with Ada.Directories;
with Ada.Characters.Handling;
with Ada.Strings.Fixed;
with Ada.Exceptions;

package body File_Attributes is

   use type Ada.Directories.File_Kind;

   function Stream_Name (Path, Name : String) return String is
     (Path & ":" & Name);

   --  A probe file in the directory, written and read back: the only honest
   --  test, since the file system's name says less than its behavior. ntfs3
   --  on Linux, a FAT32 stick and a network share all answer differently.
   function Supported (Path : String) return Boolean is
      use Ada.Text_IO;
      Directory : constant String :=
        (if Ada.Directories.Exists (Path)
           and then Ada.Directories.Kind (Path) = Ada.Directories.Directory
         then Path
         else Ada.Directories.Containing_Directory (Path));
      Probe : constant String :=
        Ada.Directories.Compose (Directory, "PDSDIR.probe");
      File  : File_Type;
      Ok    : Boolean := False;
   begin
      Create (File, Out_File, Probe);
      Put_Line (File, "probe");
      Close (File);

      begin
         Create (File, Out_File, Stream_Name (Probe, Code_Page_Attribute));
         Put_Line (File, "probe");
         Close (File);
         Open (File, In_File, Stream_Name (Probe, Code_Page_Attribute));
         Ok := not End_Of_File (File) and then Get_Line (File) = "probe";
         Close (File);
      exception
         when others =>
            if Is_Open (File) then
               Close (File);
            end if;
            Ok := False;
      end;

      if Ada.Directories.Exists (Probe) then
         Ada.Directories.Delete_File (Probe);
      end if;
      return Ok;
   exception
      when others =>
         --  A directory we cannot write in tells us nothing about streams,
         --  and is not this package's business to report.
         if Is_Open (File) then
            Close (File);
         end if;
         if Ada.Directories.Exists (Probe) then
            Ada.Directories.Delete_File (Probe);
         end if;
         return False;
   end Supported;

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
         Ada.Exceptions.Raise_Exception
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
