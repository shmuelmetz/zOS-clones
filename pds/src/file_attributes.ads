--  File_Attributes -- the operating-system layer for extended attributes.
--
--  Support is a property of the file system, not of the platform
--  (framework.md 4.1, after Shmuel, 27 December 2026): one Linux system
--  carries them on ext4 or XFS and not on a vfat stick, so Supported asks the
--  file system a library is on, at run time, and the answer is remembered per
--  library rather than decided when the program was built.
--
--  The attribute this package reads and writes is a member's own copy of what
--  the directory entry file holds, for the case the entry file cannot cover:
--  a member carried on its own, away from its library. The entry file stays
--  authoritative where the two disagree.
--
--  There is one body per operating system, in src/posix and src/windows,
--  chosen by the TARGET_OS scenario variable of pds.gpr. No conditional code
--  above this line.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

package File_Attributes is

   --  The attribute names, spelled as each platform wants them. POSIX
   --  requires the "user." namespace for anything that is not the kernel's.
   Code_Page_Attribute : constant String := "zosclones.codepage";

   --  Raised when an attribute exists but cannot be read, which is a fault
   --  worth reporting rather than a member without the attribute.
   Attribute_Error : exception;

   --  Does the file system holding this path carry extended attributes?
   --  Asked once per library: the answer is a property of the mount, not of
   --  the file.
   function Supported (Path : String) return Boolean;

   --  The value of an attribute, or the empty string when the file does not
   --  carry it. A file system without extended attributes answers "".
   function Read (Path, Name : String) return String;

   --  Write an attribute. Where the file system does not carry them this does
   --  nothing and says so, rather than failing: a library on a FAT32 stick
   --  loses nothing it has today.
   procedure Write
     (Path, Name, Value : String; Written : out Boolean);

end File_Attributes;
