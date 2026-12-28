--  Volume_Geometry -- Windows body. See the specification for what this is.
--
--  GetDiskFreeSpaceW answers, for the volume holding a path, the sectors to
--  the cluster and the octets to the sector, which is exactly the pair this
--  package exists to report. It wants a root -- "C:\" or "\\server\share\" --
--  so the path is cut back to one.
--
--  The wide entry, not the ANSI one: a root is usually a drive letter and so
--  ASCII whatever the path below it holds, but a UNC root carries a server
--  and share name, and those may be anything Unicode allows. The ANSI entry
--  would fail on such a root, and the failure would arrive here as "the
--  volume did not answer", which reads as a volume without geometry rather
--  than as a name this program could not spell.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 28 December 2026.

with Interfaces.C;
with Ada.Directories;
with Ada.Strings.UTF_Encoding.Wide_Strings;
with Diagnostics;

package body Volume_Geometry is

   use type Interfaces.C.unsigned_long;

   subtype DWORD is Interfaces.C.unsigned_long;

   --  The parameter names are the vendor's, as its documentation has them:
   --  what GetDiskFreeSpaceW calls bytes this package calls octets, but the
   --  name of somebody else's field is theirs (framework.md 8.2).
   function Get_Disk_Free_Space
     (Root_Path_Name      : Interfaces.C.wchar_array;
      Sectors_Per_Cluster : access DWORD;
      Bytes_Per_Sector    : access DWORD;
      Free_Clusters       : access DWORD;
      Total_Clusters      : access DWORD) return Interfaces.C.int
   with Import, Convention => Stdcall, External_Name => "GetDiskFreeSpaceW";

   Separator : constant Character := '\';

   --  A UNC root is "\\server\share\": the fourth separator ends it.
   Separators_In_UNC_Root : constant := 4;

   --  The root of the volume a path is on, which is what the system call
   --  wants: "C:\" for a lettered volume, "\\server\share\" for a share, and
   --  the path itself where it is neither, so that the call may say what is
   --  wrong with it rather than this function guessing.
   function Root_Of (Path : String) return String is
      Full : constant String := Ada.Directories.Full_Name (Path);

      function Has_Drive_Letter return Boolean is
        (Full'Length >= 2 and then Full (Full'First + 1) = ':');

      function Is_UNC return Boolean is
        (Full'Length > 2
         and then Full (Full'First .. Full'First + 1) = Separator & Separator);

      function End_Of_UNC_Root return Natural is
         Separators_Seen : Natural := 0;
      begin
         for Position in Full'Range loop
            if Full (Position) = Separator then
               Separators_Seen := Separators_Seen + 1;
               if Separators_Seen = Separators_In_UNC_Root then
                  return Position;
               end if;
            end if;
         end loop;
         return 0;
      end End_Of_UNC_Root;

   begin
      if Has_Drive_Letter then
         return Full (Full'First .. Full'First + 1) & Separator;
      end if;

      if Is_UNC then
         declare
            Last : constant Natural := End_Of_UNC_Root;
         begin
            --  A share named without its trailing separator is still a root
            --  once one is added.
            if Last = 0 then
               return Full & Separator;
            end if;
            return Full (Full'First .. Last);
         end;
      end if;

      return Full;
   end Root_Of;

   function Of_Path (Path : String) return Units is
      Root : constant String := Root_Of (Path);

      Sectors_Per_Cluster : aliased DWORD := 0;
      Octets_Per_Sector   : aliased DWORD := 0;
      Free_Clusters       : aliased DWORD := 0;
      Total_Clusters      : aliased DWORD := 0;

      Answered : Interfaces.C.int;
   begin
      --  GNAT hands file names over as UTF-8 here, so the root is decoded
      --  rather than widened character by character: a name outside Latin-1
      --  would otherwise arrive at the system as mojibake.
      Answered :=
        Get_Disk_Free_Space
          (Root_Path_Name      =>
             Interfaces.C.To_C
               (Ada.Strings.UTF_Encoding.Wide_Strings.Decode (Root)),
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
            "the volume at " & Root & " did not answer with its sector and" &
            " cluster size");
      end if;

      return (Sector_Octets  => Positive (Octets_Per_Sector),
              Cluster_Octets =>
                Positive (Octets_Per_Sector * Sectors_Per_Cluster));
   exception
      when Ada.Strings.UTF_Encoding.Encoding_Error =>
         Diagnostics.Fail
           (Unknown'Identity,
            "the name of the volume root " & Root & " is not the UTF-8 this" &
            " build expects of a file name, so the file system could not be" &
            " asked for its sector and cluster size");
   end Of_Path;

end Volume_Geometry;
