--  Volume_Geometry -- POSIX body. See the specification for what this is.
--
--  statvfs answers f_frsize, the fundamental block size of the file system,
--  which is its unit of allocation and so the cluster here. The device's own
--  sector is not in statvfs at all and comes from c_volume_posix.c beside
--  this file: sysfs on Linux, an ioctl on macOS and the BSDs.
--
--  Both numbers are asked for through that C file, which includes the
--  system's own headers. This body used to declare struct statvfs as a block
--  of octets and read f_bsize and f_frsize by position, with the offsets
--  written down as named constants and the result checked for plausibility.
--  Naming an offset does not remove the dependency on the layout: it labels
--  it, and the layout is the system's to change, on a system this was never
--  built on (Shmuel, 28 December 2026: "Wrapping a magic number in a named
--  constant doesn't eliminate the dependency. are there C header files for
--  those structures?"). There are, so the header does the arithmetic and
--  nothing here knows where a field sits.
--
--  Of_Path still refuses a figure that cannot be a file system's allocation
--  unit -- not a power of two, not a multiple of the 512 octets POSIX counts
--  allocation in, or larger than a megabyte. That check no longer guards a
--  layout assumption; it guards against a file system that answers with
--  something it should not, since a wrong cluster size would charge every
--  member wrongly, which is the fault this layer was written to end.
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

   --  The file system's allocation unit, asked for through the C file
   --  beside this one, which includes <sys/statvfs.h> and so lets the
   --  header do the arithmetic. This body used to call statvfs itself and
   --  read f_frsize and f_bsize by position: naming the offsets did not
   --  remove the dependency on a layout that is the system's to change
   --  (Shmuel, 28 December 2026). 0 where the call failed.
   function Cluster_From_C
     (Path : Interfaces.C.Strings.chars_ptr) return Interfaces.C.long
   with Import, Convention => C, External_Name => "zc_cluster_octets";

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

      Path_For_C : Interfaces.C.Strings.chars_ptr :=
        Interfaces.C.Strings.New_String (Absolute_Path);
      Path_For_Device : Interfaces.C.Strings.chars_ptr :=
        Interfaces.C.Strings.New_String (Absolute_Path);

      Answered       : Interfaces.C.long;
      Cluster_Octets : Natural;
   begin
      Answered := Cluster_From_C (Path_For_C);
      Interfaces.C.Strings.Free (Path_For_C);

      if Integer (Answered) <= 0 then
         Diagnostics.Fail
           (Unknown'Identity,
            "statvfs could not read the file system holding " &
            Absolute_Path);
      end if;

      Cluster_Octets := Natural (Answered);

      if Cluster_Octets mod POSIX_Block_Octets /= 0
        or else Cluster_Octets > Largest_Cluster_Octets
        or else not Is_Power_Of_Two (Cluster_Octets)
      then
         Diagnostics.Fail
           (Unknown'Identity,
            "the file system holding " & Absolute_Path & " allocates in" &
            Natural'Image (Cluster_Octets) & " octets, which no file system" &
            " allocates in: it must be a power of two, a multiple of the" &
            Natural'Image (POSIX_Block_Octets) & " octets POSIX counts" &
            " allocation in, and no larger than" &
            Natural'Image (Largest_Cluster_Octets));
      end if;

      declare
         Device_Sector : constant Integer :=
           Integer (Device_Sector_Octets (Path_For_Device));
      begin
         Interfaces.C.Strings.Free (Path_For_Device);

         --  A file system with no device behind it -- a tmpfs, a procfs, an
         --  overlay -- leaves the sector 0. The cluster is what a library is
         --  counted in, so space is still modelled there.
         return (Level          => Units_Level,
                 Cluster_Octets => Cluster_Octets,
                 Sector_Octets  => Natural'Max (Device_Sector, 0));
      end;
   end Of_Path;

end Volume_Geometry;
