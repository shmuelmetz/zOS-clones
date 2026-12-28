--  File_Attributes -- the operating-system layer for extended attributes.
--
--  Support is a property of the file system, not of the platform: one Linux
--  system carries them on ext4 or XFS and not on a vfat stick. There is no
--  Supported function and no probe, because there is nothing to ask: an
--  attribute that is not there and a file system that cannot hold one have
--  the same consequence for every caller -- nothing to use -- so Read simply
--  returns the empty string for both (Shmuel, 27 December 2026: "why the
--  dummy write? extract the EA; not present and not defined have the same
--  consequence"). Write says whether it got through, which is the only place
--  the difference shows.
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


   --  The architectural level of what the code page attribute holds. The
   --  value is written as "<level> <page>", so that the attribute says what
   --  shape it is in rather than leaving a reader to infer it from the one
   --  field there happens to be today (Shmuel, 28 December 2026: "in all
   --  visible major data structures, include an architectural level", and
   --  "part of the structure itself, so it's not limited to specific file
   --  systems" -- an alternate data stream on NTFS and a user.* attribute on
   --  POSIX carry the same structure, levelled the same way).
   Code_Page_Level : constant := 1;

   --  The value of an attribute, or the empty string when the file does not
   --  carry it. A file system without extended attributes answers "".
   function Read (Path, Name : String) return String;

   --  The code page a file carries in its own attribute, or "" where it
   --  carries none. Raises Attribute_Error where the attribute is there but
   --  its level is not one this build knows: a value in a shape we cannot
   --  read is a fault to report, not a member without a code page.
   function Read_Code_Page (Path : String) return String;

   --  Write the code page attribute, levelled. Written says whether the file
   --  system took it.
   procedure Write_Code_Page
     (Path, Page : String; Written : out Boolean);

   --  Write an attribute. Where the file system does not carry them this does
   --  nothing and says so, rather than failing: a library on a FAT32 stick
   --  loses nothing it has today.
   procedure Write
     (Path, Name, Value : String; Written : out Boolean);

end File_Attributes;
