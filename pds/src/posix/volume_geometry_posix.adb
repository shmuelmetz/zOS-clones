--  Volume_Geometry -- POSIX body. See the specification for what this is.
--
--  statvfs answers f_frsize, the fundamental block size of the file system,
--  which is its unit of allocation and so the cluster here. The sector is the
--  512 octets POSIX fixes for st_blocks: "the number of blocks allocated for
--  this object ... in 512-byte units" is the one unit the standard names, so
--  it is the one this package reports rather than a guess at the medium.
--  Where a caller needs the device's own sector, Linux has BLKSSZGET and the
--  BSDs DIOCGSECTORSIZE, both of which need a device rather than a path and
--  a privilege a user program may not have; that is a port's business, not
--  this layer's.
--
--  The two fields are read by position in the structure, which is a layout
--  assumption and is therefore checked rather than trusted. Verified on
--  openSUSE Leap 16.1 under WSL, 28 December 2026, with a C program using
--  offsetof: unsigned long is 8 octets, f_bsize sits at 0 and f_frsize at 8,
--  the structure is 112 octets, and /tmp reports 4096 for both. The Ada here
--  is NOT built on that system -- GNAT is not installed there and installing
--  it wants a password that is his to type -- so what is verified is the
--  layout, which was the risk, and that the body passes GNAT's semantic
--  analysis. What awaits a POSIX build is running it.
--
--  Because it stays an assumption, Of_Path refuses a figure that cannot be a
--  file system's allocation unit rather than passing it on: a wrong position
--  shows up as a number that is not a power of two in the range file systems
--  use, and a refusal naming the figure tells whoever ports this exactly what
--  to look at. A silently wrong cluster size would charge every member
--  wrongly, which is the fault this layer was written to end.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 28 December 2026.

with Interfaces.C;
with Interfaces.C.Strings;
with Ada.Directories;
with Diagnostics;

package body Volume_Geometry is

   --  The unit POSIX counts a file's allocation in (st_blocks). It is an
   --  accounting unit, not a medium's, so it is not reported as the sector;
   --  it survives here only as the figure a cluster must be a multiple of.
   POSIX_Block_Octets : constant := 512;

   --  The device's own sector, from the operating-system layer in
   --  posix/c_volume.c: the octets the device reads and writes, which
   --  statvfs does not report. -1 where there is no device to ask -- a
   --  tmpfs, a procfs, an overlay, a driver that does not answer -- and then
   --  this body refuses rather than inventing a figure (Shmuel, 28 December
   --  2026: "Report the device's sector").
   function Device_Sector_Octets
     (Path : Interfaces.C.Strings.chars_ptr) return Interfaces.C.int
   with Import, Convention => C, External_Name => "zc_physical_sector";

   --  Bigger than any allocation unit a file system uses, and small enough
   --  that a word read from the wrong position is unlikely to pass for one.
   Largest_Cluster_Octets : constant := 2 ** 20;

   --  struct statvfs, as much of it as this body needs: it is read for two
   --  words at the front and the rest is room for the system to write into,
   --  since the structure's length differs between systems.
   Statvfs_Octets : constant := 256;

   type Statvfs_Storage is
     array (1 .. Statvfs_Octets) of Interfaces.C.unsigned_char;

   --  Which word of the structure holds what, counting from one.
   Word_Of_Block_Size      : constant := 1;   --  f_bsize
   Word_Of_Fragment_Size   : constant := 2;   --  f_frsize

   function Statvfs
     (Path    : Interfaces.C.Strings.chars_ptr;
      Storage : access Statvfs_Storage) return Interfaces.C.int
   with Import, Convention => C, External_Name => "statvfs";

   --  One unsigned long out of the structure, least significant octet first,
   --  as every system this builds for stores it.
   function Word
     (Storage : Statvfs_Storage; Which : Positive) return Natural
   is
      Octets_Per_Word : constant := Interfaces.C.unsigned_long'Size / 8;
      First_Octet     : constant Positive :=
        (Which - 1) * Octets_Per_Word + 1;
      Value           : Natural := 0;
   begin
      for Offset in reverse 0 .. Octets_Per_Word - 1 loop
         Value := Value * 256 + Natural (Storage (First_Octet + Offset));
      end loop;
      return Value;
   end Word;

   function Is_Power_Of_Two (Number : Positive) return Boolean is
      Remaining : Positive := Number;
   begin
      while Remaining > 1 loop
         if Remaining mod 2 /= 0 then
            return False;
         end if;
         Remaining := Remaining / 2;
      end loop;
      return True;
   end Is_Power_Of_Two;

   function Of_Path (Path : String) return Units is
      Absolute_Path : constant String := Ada.Directories.Full_Name (Path);

      Storage   : aliased Statvfs_Storage := [others => 0];
      Path_For_C : Interfaces.C.Strings.chars_ptr :=
        Interfaces.C.Strings.New_String (Absolute_Path);
      Path_For_Device : Interfaces.C.Strings.chars_ptr :=
        Interfaces.C.Strings.New_String (Absolute_Path);

      Answered       : Interfaces.C.int;
      Cluster_Octets : Natural;
   begin
      Answered := Statvfs (Path_For_C, Storage'Access);
      Interfaces.C.Strings.Free (Path_For_C);

      if Integer (Answered) /= 0 then
         Diagnostics.Fail
           (Unknown'Identity,
            "statvfs could not read the file system holding " & Absolute_Path);
      end if;

      --  f_frsize is the allocation unit; a system that leaves it 0 means
      --  f_bsize, which is then the only size it reports.
      Cluster_Octets := Word (Storage, Word_Of_Fragment_Size);
      if Cluster_Octets = 0 then
         Cluster_Octets := Word (Storage, Word_Of_Block_Size);
      end if;

      if Cluster_Octets = 0
        or else Cluster_Octets mod POSIX_Block_Octets /= 0
        or else Cluster_Octets > Largest_Cluster_Octets
        or else not Is_Power_Of_Two (Cluster_Octets)
      then
         Diagnostics.Fail
           (Unknown'Identity,
            "statvfs on " & Absolute_Path & " answered with a block size of" &
            Natural'Image (Cluster_Octets) & ", which no file system" &
            " allocates in: it must be a power of two, a multiple of the" &
            Natural'Image (POSIX_Block_Octets) & " octets POSIX counts" &
            " allocation in, and no larger than" &
            Natural'Image (Largest_Cluster_Octets) & ". Either this system's" &
            " struct statvfs holds f_bsize and f_frsize somewhere other than" &
            " its first two words, which is where this body reads them, or" &
            " the call wrote nothing");
      end if;

      declare
         Device_Sector : constant Integer :=
           Integer (Device_Sector_Octets (Path_For_Device));
      begin
         Interfaces.C.Strings.Free (Path_For_Device);

         if Device_Sector <= 0 then
            Diagnostics.Fail
              (Unknown'Identity,
               "the device holding " & Absolute_Path & " would not say how" &
               " large its sectors are. The file system allocates in blocks" &
               " of" & Natural'Image (Cluster_Octets) & " octets, but what" &
               " the device itself reads and writes is what this reports," &
               " and a file system with no device behind it -- a tmpfs, a" &
               " procfs, an overlay -- has no such figure to give");
         end if;

         return (Sector_Octets  => Device_Sector,
                 Cluster_Octets => Cluster_Octets);
      end;
   end Of_Path;

end Volume_Geometry;
