--  Volume_Geometry -- Windows body. See the specification for what this is.
--
--  Both numbers come from c_volume_windows.c beside this file, which
--  includes <windows.h> and <winioctl.h>:
--
--    the cluster  GetVolumePathNameW for the volume holding the path, then
--                 GetDiskFreeSpaceW, whose sectors per cluster times octets
--                 per sector is what the file system allocates in;
--    the sector   the device's own, through IOCTL_STORAGE_QUERY_PROPERTY
--                 with StorageAccessAlignmentProperty, which
--                 GetDiskFreeSpaceW does not report: on an Advanced Format
--                 disk the device writes 4096 octets while the volume
--                 presents 512 (Shmuel, 28 December 2026: "Report the
--                 device's sector").
--
--  This body used to make those calls itself, declaring
--  STORAGE_PROPERTY_QUERY and STORAGE_ACCESS_ALIGNMENT_DESCRIPTOR as Ada
--  records and writing IOCTL_STORAGE_QUERY_PROPERTY as 16#2D1400#, the
--  number CTL_CODE composes today. Both were transcriptions of winioctl.h,
--  and a transcription is a copy nothing keeps in step (Shmuel, 28 December
--  2026: "use official copy, header and macro files rather than magic
--  numbers"). The header now composes the code and lays out the structures.
--
--  The two C functions have the same names and the same UTF-8 path argument
--  as the POSIX pair, so this body and its POSIX counterpart import the
--  same things and differ only in what the C does.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 28 December 2026.

with Ada.Directories;
with Interfaces.C.Strings;
with Diagnostics;

package body Volume_Geometry is

   --  The file system's allocation unit for the volume holding the path, in
   --  octets, or 0 where the system would not say.
   function Cluster_From_C
     (Path : Interfaces.C.Strings.chars_ptr) return Interfaces.C.long
   with Import, Convention => C, External_Name => "zc_cluster_octets";

   --  What the device itself reads and writes, or 0 where there is no device
   --  to ask: a network share, or a driver that does not answer the
   --  alignment query.
   function Device_Sector_From_C
     (Path : Interfaces.C.Strings.chars_ptr) return Interfaces.C.long
   with Import, Convention => C, External_Name => "zc_physical_sector";

   function Of_Path (Path : String) return Units is
      Absolute_Path : constant String := Ada.Directories.Full_Name (Path);

      Path_For_Cluster : Interfaces.C.Strings.chars_ptr :=
        Interfaces.C.Strings.New_String (Absolute_Path);
      Path_For_Device  : Interfaces.C.Strings.chars_ptr :=
        Interfaces.C.Strings.New_String (Absolute_Path);

      Cluster_Answer : Interfaces.C.long;
      Device_Answer  : Interfaces.C.long;
   begin
      Cluster_Answer := Cluster_From_C (Path_For_Cluster);
      Interfaces.C.Strings.Free (Path_For_Cluster);

      Device_Answer := Device_Sector_From_C (Path_For_Device);
      Interfaces.C.Strings.Free (Path_For_Device);

      if Integer (Cluster_Answer) <= 0 then
         Diagnostics.Fail
           (Unknown'Identity,
            "the volume holding " & Absolute_Path & " did not answer with" &
            " its allocation unit: GetVolumePathNameW or GetDiskFreeSpaceW" &
            " failed, which happens on a path the system cannot resolve to" &
            " a volume");
      end if;

      --  A device that will not answer leaves the sector 0. The cluster is
      --  what a library is counted in, so space is still modelled.
      return (Level          => Units_Level,
              Cluster_Octets => Positive (Cluster_Answer),
              Sector_Octets  => Natural'Max (Natural (Device_Answer), 0));
   end Of_Path;

end Volume_Geometry;
