--  Volume_Geometry -- Windows body. See the specification for what this is.
--
--  GetDiskFreeSpaceW answers, for the volume holding a path, the sectors to
--  the cluster and the octets to the sector, which is exactly the pair this
--  package exists to report.
--
--  It wants the volume's mount point rather than a path, and the system is
--  asked for that too, with GetVolumePathNameW, instead of this body cutting
--  the path back to "C:\" itself. A volume need not be mounted on a drive
--  letter: Windows mounts one on a directory as well, so a library at
--  C:\mnt\data\LIB may sit on a different volume from C:\, and a body that
--  trimmed to the drive letter would report the geometry of the wrong volume
--  -- a wrong number, silently, which is the one failure this service exists
--  to prevent. The call handles the lettered, mounted and UNC cases alike,
--  and knows which is which better than a parser here could.
--
--  The wide entries, not the ANSI ones: a drive-letter root is ASCII whatever
--  the path below it holds, but a mount point or a UNC share carries names
--  that may be anything Unicode allows, and the ANSI entry would fail on one
--  -- the failure arriving here as "the volume did not answer", which reads
--  as a volume without geometry rather than as a name this program could not
--  spell.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 28 December 2026.

with Interfaces;
with Interfaces.C;
with Ada.Directories;
with System;
with Ada.Strings.UTF_Encoding.Wide_Strings;
with Diagnostics;

package body Volume_Geometry is

   use type Interfaces.C.unsigned_long;

   subtype DWORD is Interfaces.C.unsigned_long;

   --  Long enough for a path Windows will accept here, and for the mount
   --  point of any volume on it.
   Longest_Path : constant := 32_768;

   --  The parameter names are the vendor's, as its documentation has them:
   --  what these calls name in bytes this package names in octets, but the
   --  name of somebody else's field is theirs (framework.md 8.2).
   function Get_Disk_Free_Space
     (Root_Path_Name      : Interfaces.C.wchar_array;
      Sectors_Per_Cluster : access DWORD;
      Bytes_Per_Sector    : access DWORD;
      Free_Clusters       : access DWORD;
      Total_Clusters      : access DWORD) return Interfaces.C.int
   with Import, Convention => Stdcall, External_Name => "GetDiskFreeSpaceW";

   function Get_Volume_Path_Name
     (File_Name        : Interfaces.C.wchar_array;
      Volume_Path_Name : out Interfaces.C.wchar_array;
      Buffer_Length    : DWORD) return Interfaces.C.int
   with Import, Convention => Stdcall, External_Name => "GetVolumePathNameW";

   --  What follows asks the device itself for its sector, which
   --  GetDiskFreeSpaceW does not report: that call answers the sector the
   --  volume presents, and on an Advanced Format disk the device writes
   --  4096 octets while presenting 512 (Shmuel, 28 December 2026: "Report
   --  the device's sector"). The query is StorageAccessAlignmentProperty,
   --  put to a handle on the volume opened with no access rights at all,
   --  which asks for information about the device without asking to read it
   --  and so needs no privilege.
   Storage_Access_Alignment_Property : constant DWORD := 6;
   Property_Standard_Query           : constant DWORD := 0;

   --  IOCTL_STORAGE_QUERY_PROPERTY, as winioctl.h composes it.
   Ioctl_Storage_Query_Property : constant DWORD := 16#2D1400#;

   Open_Existing     : constant DWORD := 3;
   File_Share_Read   : constant DWORD := 1;
   File_Share_Write  : constant DWORD := 2;
   Invalid_Handle    : constant := -1;

   type Handle is new Interfaces.Integer_64;

   type Storage_Property_Query is record
      Property_Id           : DWORD;
      Query_Type            : DWORD;
      Additional_Parameters : DWORD;
   end record
   with Convention => C;

   type Storage_Access_Alignment_Descriptor is record
      Version                         : DWORD;
      Size                            : DWORD;
      Bytes_Per_Cache_Line            : DWORD;
      Bytes_Offset_For_Cache_Alignment : DWORD;
      Bytes_Per_Logical_Sector        : DWORD;
      Bytes_Per_Physical_Sector       : DWORD;
      Bytes_Offset_For_Sector_Alignment : DWORD;
   end record
   with Convention => C;

   function Create_File
     (File_Name             : Interfaces.C.wchar_array;
      Desired_Access        : DWORD;
      Share_Mode            : DWORD;
      Security_Attributes   : System.Address;
      Creation_Disposition  : DWORD;
      Flags_And_Attributes  : DWORD;
      Template_File         : System.Address) return Handle
   with Import, Convention => Stdcall, External_Name => "CreateFileW";

   function Close_Handle (Object : Handle) return Interfaces.C.int
   with Import, Convention => Stdcall, External_Name => "CloseHandle";

   function Device_Io_Control
     (Device          : Handle;
      Control_Code    : DWORD;
      In_Buffer       : access Storage_Property_Query;
      In_Size         : DWORD;
      Out_Buffer      : access Storage_Access_Alignment_Descriptor;
      Out_Size        : DWORD;
      Bytes_Returned  : access DWORD;
      Overlapped      : System.Address) return Interfaces.C.int
   with Import, Convention => Stdcall, External_Name => "DeviceIoControl";

   --  The mount point of the volume holding a path: "C:\", "C:\mnt\data\" or
   --  "\\server\share\", as the system reports it.
   function Mount_Point_Of (Path : String) return Interfaces.C.wchar_array is
      Absolute_Path : constant String := Ada.Directories.Full_Name (Path);
      Wide_Path : constant Interfaces.C.wchar_array :=
        Interfaces.C.To_C
          (Ada.Strings.UTF_Encoding.Wide_Strings.Decode (Absolute_Path));

      Mount_Point : Interfaces.C.wchar_array (0 .. Longest_Path) :=
        [others => Interfaces.C.wide_nul];
      Answered    : Interfaces.C.int;
   begin
      Answered :=
        Get_Volume_Path_Name
          (File_Name        => Wide_Path,
           Volume_Path_Name => Mount_Point,
           Buffer_Length    => Mount_Point'Length);

      if Integer (Answered) = 0 then
         Diagnostics.Fail
           (Unknown'Identity,
            "Windows would not say which volume holds " & Absolute_Path &
            ", so its sector and cluster size could not be asked for");
      end if;

      return Mount_Point;
   end Mount_Point_Of;

   --  The device's own sector, for the volume mounted at Mount_Point, or 0
   --  where there is no device to ask: a network share, a volume whose
   --  driver does not answer the query. 0 means "not available", and Of_Path
   --  turns it into a refusal rather than a number.
   function Device_Sector_Octets
     (Mount_Point : Interfaces.C.wchar_array) return Natural
   is
      --  "\\.\C:" -- the volume as a device, which is the mount point
      --  without its trailing separator. A mount point that is not a drive
      --  letter (a share, a volume mounted on a directory) names no device
      --  this way, and the open fails, which is the answer.
      Device_Prefix : constant Wide_String := "\\.\";

      Mounted_At : constant Wide_String :=
        Interfaces.C.To_Ada (Mount_Point);
      Without_Separator : constant Wide_String :=
        (if Mounted_At'Length > 0
           and then Mounted_At (Mounted_At'Last) = '\'
         then Mounted_At (Mounted_At'First .. Mounted_At'Last - 1)
         else Mounted_At);

      Volume : Handle;
      Query  : aliased Storage_Property_Query :=
        (Property_Id           => Storage_Access_Alignment_Property,
         Query_Type            => Property_Standard_Query,
         Additional_Parameters => 0);
      Alignment : aliased Storage_Access_Alignment_Descriptor :=
        (others => 0);
      Returned  : aliased DWORD := 0;
      Answered  : Interfaces.C.int;
   begin
      Volume :=
        Create_File
          (File_Name            =>
             Interfaces.C.To_C (Device_Prefix & Without_Separator),
           Desired_Access       => 0,   --  information only: no privilege
           Share_Mode           => File_Share_Read + File_Share_Write,
           Security_Attributes  => System.Null_Address,
           Creation_Disposition => Open_Existing,
           Flags_And_Attributes => 0,
           Template_File        => System.Null_Address);

      if Volume = Invalid_Handle then
         return 0;
      end if;

      Answered :=
        Device_Io_Control
          (Device         => Volume,
           Control_Code   => Ioctl_Storage_Query_Property,
           In_Buffer      => Query'Access,
           In_Size        => Query'Size / 8,
           Out_Buffer     => Alignment'Access,
           Out_Size       => Alignment'Size / 8,
           Bytes_Returned => Returned'Access,
           Overlapped     => System.Null_Address);

      declare
         Closed : constant Interfaces.C.int := Close_Handle (Volume);
         pragma Unreferenced (Closed);
      begin
         null;
      end;

      if Integer (Answered) = 0 then
         return 0;
      end if;
      return Natural (Alignment.Bytes_Per_Physical_Sector);
   end Device_Sector_Octets;

   function Of_Path (Path : String) return Units is
      Mount_Point : constant Interfaces.C.wchar_array := Mount_Point_Of (Path);

      Sectors_Per_Cluster : aliased DWORD := 0;
      Octets_Per_Sector   : aliased DWORD := 0;
      Free_Clusters       : aliased DWORD := 0;
      Total_Clusters      : aliased DWORD := 0;

      Answered : Interfaces.C.int;
   begin
      Answered :=
        Get_Disk_Free_Space
          (Root_Path_Name      => Mount_Point,
           Sectors_Per_Cluster => Sectors_Per_Cluster'Access,
           Bytes_Per_Sector    => Octets_Per_Sector'Access,
           Free_Clusters       => Free_Clusters'Access,
           Total_Clusters      => Total_Clusters'Access);

      if Integer (Answered) = 0
        or else Octets_Per_Sector = 0
        or else Sectors_Per_Cluster = 0
      then
         Diagnostics.Fail
           (Unknown'Identity,
            "the volume holding " & Path & " did not answer with its" &
            " allocation unit");
      end if;

      --  The cluster is the file system's: the sectors it presents, times
      --  the octets it presents in each. The sector reported is the
      --  device's, which is a different question and is asked of the device.
      declare
         Cluster_Octets : constant Positive :=
           Positive (Octets_Per_Sector * Sectors_Per_Cluster);
         Device_Sector  : constant Natural :=
           Device_Sector_Octets (Mount_Point);
      begin
         if Device_Sector = 0 then
            Diagnostics.Fail
              (Unknown'Identity,
               "the device holding " & Path & " would not say how large its" &
               " sectors are. The volume allocates in clusters of" &
               Natural'Image (Cluster_Octets) & " octets and presents" &
               Natural'Image (Natural (Octets_Per_Sector)) &
               "-octet sectors, but what the device itself reads and writes" &
               " is what this reports, and a network share or a driver that" &
               " does not answer the alignment query has no such figure to" &
               " give");
         end if;

         return (Sector_Octets  => Device_Sector,
                 Cluster_Octets => Cluster_Octets);
      end;
   exception
      when Ada.Strings.UTF_Encoding.Encoding_Error =>
         Diagnostics.Fail
           (Unknown'Identity,
            "the name " & Path & " is not the UTF-8 this build expects of a" &
            " file name, so the file system could not be asked for its" &
            " sector and cluster size");
   end Of_Path;

end Volume_Geometry;
