--  File_Attributes -- POSIX body (Linux, the BSDs, macOS, and OS/2 through
--  its own EA calls when that port comes). See the specification.
--
--  Extended attributes here live in the "user." namespace, which is the one
--  an unprivileged program may write. They are carried by ext2, ext3, ext4,
--  XFS, Btrfs, JFS, ZFS, F2FS and others, and not by vfat, exfat or ntfs3
--  mounted for interchange. A read of an absent attribute and a read on a
--  file system that has none both answer "", which is all any caller needs.
--
--  The calls are reached through a thin C layer, c_xattr.c, because the
--  names and argument lists differ between Linux (setxattr with a flags
--  argument) and the BSDs (extattr_set_file with a namespace argument); the
--  C file hides that difference, and nothing above this body sees it.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Interfaces.C;
with Interfaces.C.Strings;
with Ada.Characters.Handling;
with Ada.Strings.Fixed;
with Diagnostics;

package body File_Attributes is

   use Interfaces.C;

   Max_Value : constant := 256;

   --  int zc_xattr_get (const char *path, const char *name,
   --                    char *buffer, int size);
   --  Returns the length written, 0 when the attribute is absent, and -1 on
   --  an error the caller should report.
   function C_Get
     (Path, Name : Interfaces.C.Strings.chars_ptr;
      Buffer     : access char;
      Size       : int) return int
     with Import, Convention => C, External_Name => "zc_xattr_get";

   --  int zc_xattr_set (const char *path, const char *name,
   --                    const char *value, int size);
   function C_Set
     (Path, Name, Value : Interfaces.C.Strings.chars_ptr;
      Size              : int) return int
     with Import, Convention => C, External_Name => "zc_xattr_set";

   function Full_Name (Name : String) return String is ("user." & Name);

   function Read (Path, Name : String) return String is
      use Interfaces.C.Strings;
      P      : chars_ptr := New_String (Path);
      N      : chars_ptr := New_String (Full_Name (Name));
      Buffer : aliased char_array (1 .. Max_Value) := [others => char'First];
      Length : int;
   begin
      Length := C_Get (P, N, Buffer (1)'Access, int (Max_Value));
      Free (P);
      Free (N);
      if Length <= 0 then
         return "";   --  absent, or a file system that carries none
      end if;
      return Ada.Characters.Handling.To_Upper
               (Ada.Strings.Fixed.Trim
                  (To_Ada (Buffer (1 .. size_t (Length)), Trim_Nul => False),
                   Ada.Strings.Both));
   end Read;

   procedure Write
     (Path, Name, Value : String; Written : out Boolean)
   is
      use Interfaces.C.Strings;
      P : chars_ptr := New_String (Path);
      N : chars_ptr := New_String (Full_Name (Name));
      V : chars_ptr := New_String (Value);
      Result : int;
   begin
      Result := C_Set (P, N, V, int (Value'Length));
      Free (P);
      Free (N);
      Free (V);
      Written := Result = 0;
   end Write;


   -----------------------------------------------------------------
   --  The code page attribute, with its level.
   -----------------------------------------------------------------

   function Read_Code_Page (Path : String) return String is
      Held : constant String := Read (Path, Code_Page_Attribute);
      Space : Natural := 0;
   begin
      if Held'Length = 0 then
         return "";
      end if;

      for I in Held'Range loop
         if Held (I) = ' ' then
            Space := I;
            exit;
         end if;
      end loop;

      if Space = 0
        or else Held (Held'First .. Space - 1) /=
                Ada.Strings.Fixed.Trim (Natural'Image (Code_Page_Level),
                                        Ada.Strings.Both)
      then
         Diagnostics.Fail
           (Attribute_Error'Identity,
            "the code page attribute on " & Path & " holds """ & Held &
            """, which does not begin with a level this build knows: it" &
            " knows level" & Natural'Image (Code_Page_Level) & ", written" &
            " as the level, a blank, then the page");
      end if;

      return Held (Space + 1 .. Held'Last);
   end Read_Code_Page;

   procedure Write_Code_Page
     (Path, Page : String; Written : out Boolean) is
   begin
      Write (Path    => Path,
             Name    => Code_Page_Attribute,
             Value   => Ada.Strings.Fixed.Trim
                          (Natural'Image (Code_Page_Level),
                           Ada.Strings.Both) & " " & Page,
             Written => Written);
   end Write_Code_Page;

end File_Attributes;
