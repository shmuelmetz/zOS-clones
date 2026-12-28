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
--  The logical sector it reports is what the file system sees: on a 512e
--  drive that is 512 while the medium writes 4096. That is the right number
--  here, because it is the unit this software's own reads and writes go in.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 28 December 2026.

with Interfaces.C;
with Ada.Directories;
with Ada.Strings.UTF_Encoding.Wide_Strings;
with Diagnostics;

package body Volume_Geometry is

   use type Interfaces.C.unsigned_long;

   subtype DWORD is Interfaces.C.unsigned_long;

   function Get_Disk_Free_Space
     (Root                 : Interfaces.C.wchar_array;
      Sectors_Per_Cluster  : access DWORD;
      Bytes_Per_Sector     : access DWORD;
      Free_Clusters        : access DWORD;
      Total_Clusters       : access DWORD) return Interfaces.C.int
   with Import, Convention => Stdcall, External_Name => "GetDiskFreeSpaceW";

   --  The root of the volume a path is on: "C:\", or "\\server\share\".
   function Root_Of (Path : String) return String is
      Full : constant String := Ada.Directories.Full_Name (Path);
   begin
      if Full'Length >= 2
        and then Full (Full'First + 1) = ':'
      then
         return Full (Full'First .. Full'First + 1) & "\";
      elsif Full'Length > 2
        and then Full (Full'First .. Full'First + 1) = "\\"
      then
         --  \\server\share\ : keep up to the fourth backslash.
         declare
            Seen : Natural := 0;
         begin
            for I in Full'Range loop
               if Full (I) = '\' then
                  Seen := Seen + 1;
                  if Seen = 4 then
                     return Full (Full'First .. I);
                  end if;
               end if;
            end loop;
            return Full & "\";
         end;
      else
         return Full;
      end if;
   end Root_Of;

   function Of_Path (Path : String) return Units is
      Root     : constant String := Root_Of (Path);
      Per_Clus : aliased DWORD := 0;
      Per_Sect : aliased DWORD := 0;
      Free     : aliased DWORD := 0;
      Total    : aliased DWORD := 0;
      Ok       : Interfaces.C.int;
   begin
      --  GNAT hands file names over as UTF-8 here, so the root is decoded
      --  rather than widened character by character: a name outside Latin-1
      --  would otherwise arrive at the system as mojibake.
      Ok := Get_Disk_Free_Space
              (Interfaces.C.To_C
                 (Ada.Strings.UTF_Encoding.Wide_Strings.Decode (Root)),
               Per_Clus'Access, Per_Sect'Access,
               Free'Access, Total'Access);
      if Integer (Ok) = 0 or else Per_Sect = 0 or else Per_Clus = 0 then
         Diagnostics.Fail
           (Unknown'Identity,
            "the volume at " & Root & " did not answer with its sector and" &
            " cluster size");
      end if;
      return (Sector_Octets  => Positive (Per_Sect),
              Cluster_Octets => Positive (Per_Sect * Per_Clus));
   exception
      when Ada.Strings.UTF_Encoding.Encoding_Error =>
         Diagnostics.Fail
           (Unknown'Identity,
            "the name of the volume root " & Root & " is not the UTF-8 this" &
            " build expects of a file name, so the file system could not be" &
            " asked for its sector and cluster size");
   end Of_Path;

end Volume_Geometry;
