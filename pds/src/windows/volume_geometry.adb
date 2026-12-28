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

with Interfaces.C;
with Ada.Directories;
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
            "the volume holding " & Path & " did not answer with its sector" &
            " and cluster size");
      end if;

      return (Sector_Octets  => Positive (Octets_Per_Sector),
              Cluster_Octets =>
                Positive (Octets_Per_Sector * Sectors_Per_Cluster));
   exception
      when Ada.Strings.UTF_Encoding.Encoding_Error =>
         Diagnostics.Fail
           (Unknown'Identity,
            "the name " & Path & " is not the UTF-8 this build expects of a" &
            " file name, so the file system could not be asked for its" &
            " sector and cluster size");
   end Of_Path;

end Volume_Geometry;
