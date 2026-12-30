--  t_space.adb -- what a library's space accounting says: clusters allocated
--  and used, waste, free room, the directory's own blocks, and a volume whose
--  units are its own and not this test's. It calls Libraries.PDS and
--  Volume_Geometry rather than driving pdsutil and parsing its report
--  (framework.md section 8, rule 13).
--
--  The volume's units are read from the volume, never stated here: a sector
--  is the device's unit of transfer and a cluster the file system's unit of
--  allocation, and a file occupies whole clusters however few octets it
--  holds. So the numbers below are computed from what the volume reports,
--  and the suite holds on a volume of 512-octet sectors and 4 KiB clusters
--  as on one with other numbers (Shmuel, 28 December 2026: "Look up sector
--  in a PC context", "Count in clusters").
--
--  Written by Claude (Opus 5) for the zOS-clones project, 30 December 2026.

with Ada.Command_Line;  use Ada.Command_Line;
with Ada.Directories;   use Ada.Directories;
with Ada.Text_IO;       use Ada.Text_IO;
with Checks;            use Checks;
with Diagnostics;
with Libraries;
with Libraries.PDS;
with Members;
with Volume_Geometry;

procedure T_Space is

   Work : constant String :=
     Compose (Compose (Compose (Compose (Current_Directory, "build"), "pds"),
                       "tests"),
              "space");

   --  A member's octets, as the library takes them.
   function Filling (Octets : Natural) return String is
      Text : constant String (1 .. Octets) := [others => 'x'];
   begin
      return Text;
   end Filling;

   Plain : constant Members.Member_Attributes := (others => <>);

   procedure Fresh_Library (Path : String) is
   begin
      if Exists (Path) then
         Delete_Tree (Path);
      end if;
      Create_Path (Path);
   end Fresh_Library;

   Lib_Path : constant String := Compose (Work, "LIB");

begin
   if Exists (Work) then
      Delete_Tree (Work);
   end if;
   Create_Path (Work);
   Fresh_Library (Lib_Path);

   ------------------------------------------------------------------
   --  The volume's own units: a cluster is what the file system
   --  allocates in, and every volume has one. A device sector is
   --  information beside it, and there may be none -- a tmpfs or an
   --  overlay has no device to ask, and allocates all the same.
   ------------------------------------------------------------------
   declare
      Units : constant Volume_Geometry.Units :=
        Volume_Geometry.Of_Path (Lib_Path);
   begin
      --  Cluster_Octets is Positive: a volume either says how it allocates
      --  or raises Unknown, so there is no zero to test for and no need for
      --  a caller to check one.
      Check ("the volume says how large a cluster is",
             Units.Cluster_Octets >= 512, True);
      Check ("the structure carries its own level",
             Units.Level, Volume_Geometry.Units_Level);
      Check ("a file of one octet occupies one cluster",
             Volume_Geometry.Clusters_Occupied (Units, 1), 1);
      Check ("and so does a file of a whole cluster",
             Volume_Geometry.Clusters_Occupied (Units, Units.Cluster_Octets),
             1);
      Check ("one octet more takes a second",
             Volume_Geometry.Clusters_Occupied
               (Units, Units.Cluster_Octets + 1),
             2);
      Check ("a file of no octets occupies nothing",
             Volume_Geometry.Clusters_Occupied (Units, 0), 0);
      --  A device sector is information beside the cluster, and there may
      --  be none: a tmpfs or an overlay has no device to ask.
      Check ("a sector of zero means no device answered",
             Volume_Geometry.Device_Known (Units),
             Units.Sector_Octets /= 0);
      Check ("the octets occupied are whole clusters",
             Volume_Geometry.Octets_Occupied (Units, 1),
             Units.Cluster_Octets);
   end;

   ------------------------------------------------------------------
   --  A library counts what its members occupy, in the volume's
   --  clusters, and says what is allocated, used, wasted and free.
   ------------------------------------------------------------------
   declare
      Units : constant Volume_Geometry.Units :=
        Volume_Geometry.Of_Path (Lib_Path);
      Cluster : constant Natural := Units.Cluster_Octets;

      --  One member of 90 octets -- a single cluster, nearly all of it
      --  waste -- and one of two clusters and a bit, which is three.
      Small : constant Natural := 90;
      Big   : constant Natural := 2 * Cluster + 1;
   begin
      declare
         L : Libraries.PDS.Handle := Libraries.PDS.Open (Lib_Path);
      begin
         Libraries.PDS.Set_Allocated_Clusters (L, 8);
         Libraries.PDS.Set_Directory_Blocks (L, 1);

         Check ("the library is allocated what it was given",
                Libraries.PDS.Allocated_Clusters (L), 8);
         Check ("and its directory has the blocks it was given",
                Libraries.PDS.Directory_Blocks (L), 1);
         Check ("an empty library uses nothing",
                Libraries.PDS.Used_Clusters (L), 0);

         Libraries.Add_Member
           (Libraries.Library'Class (L), "ALPHA", Filling (Small), Plain);
         Check ("a member of 90 octets charges one cluster",
                Libraries.PDS.Used_Clusters (L), 1);
         --  Waste is what deletion and replacement leave behind and a
         --  compress reclaims, not the slack inside a part-used cluster:
         --  the member occupies the whole cluster, and nothing has been
         --  left behind yet.
         Check ("a library nothing has been deleted from wastes nothing",
                Libraries.PDS.Wasted_Clusters (L), 0);

         Libraries.Add_Member
           (Libraries.Library'Class (L), "BETA", Filling (Big), Plain);
         Check ("a member of two clusters and one octet charges three",
                Libraries.PDS.Used_Clusters (L), 4);
         Check ("what is left is free",
                Libraries.PDS.Free_Clusters (L),
                Libraries.PDS.Allocated_Clusters (L) -
                  Libraries.PDS.Used_Clusters (L));

         --  The arithmetic the library does, asked directly: a caller that
         --  wants to know what a member will cost before adding it.
         Check ("the library says what a size will occupy",
                Libraries.PDS.Clusters_For (L, Cluster + 1), 2);
         Check ("a size of nothing occupies nothing",
                Libraries.PDS.Clusters_For (L, 0), 0);

         --  Deleting gives the room back under the free list, and leaves
         --  waste behind where the library emulates the original, which is
         --  the whole difference between the two policies.
         Libraries.Delete_Member (Libraries.Library'Class (L), "BETA");
         Check ("deleting a member gives its clusters back",
                Libraries.PDS.Used_Clusters (L), 1);
         Check ("and under the free list nothing is left behind",
                Libraries.PDS.Wasted_Clusters (L), 0);

         --  Saved, so that a library opened again states what this one was
         --  given: the allocation lives in the entry file, not in a handle.
         Libraries.Save (Libraries.Library'Class (L));
      end;
   end;

   ------------------------------------------------------------------
   --  Emulating the original: a replaced or deleted member's clusters
   --  are left behind, and only a compress reclaims them.
   ------------------------------------------------------------------
   declare
      L     : Libraries.PDS.Handle := Libraries.PDS.Open (Lib_Path);
      Units : constant Volume_Geometry.Units :=
        Volume_Geometry.Of_Path (Lib_Path);
      Reclaimed : Natural;
   begin
      Libraries.PDS.Set_Reuse (L, Libraries.PDS.Emulate_Compress);
      Libraries.PDS.Set_Allocated_Clusters (L, 8);
      Libraries.Add_Member
        (Libraries.Library'Class (L), "DELTA",
         Filling (Units.Cluster_Octets), Plain);
      Check ("the member charges its cluster",
             Libraries.PDS.Used_Clusters (L) >= 1, True);

      Libraries.Delete_Member (Libraries.Library'Class (L), "DELTA");
      Check ("emulating the original, a deleted member leaves waste behind",
             Libraries.PDS.Wasted_Clusters (L), 1);
      Check ("and the waste is not free room",
             Libraries.PDS.Free_Clusters (L),
             Libraries.PDS.Allocated_Clusters (L) -
               Libraries.PDS.Used_Clusters (L) -
               Libraries.PDS.Wasted_Clusters (L));

      Reclaimed := Libraries.PDS.Compress (L);
      Check ("a compress reclaims it, and says how much", Reclaimed, 1);
      Check ("after which nothing is wasted",
             Libraries.PDS.Wasted_Clusters (L), 0);
      Check ("a compress with nothing to reclaim reclaims nothing",
             Libraries.PDS.Compress (L), 0);
   end;

   ------------------------------------------------------------------
   --  Space as a concatenation sees it: octets, because the octet is
   --  the only unit parts on different file systems can share, with
   --  each holder's own allocation unit beside the numbers.
   ------------------------------------------------------------------
   declare
      L : constant Libraries.PDS.Handle := Libraries.PDS.Open (Lib_Path);
      S : constant Libraries.Space :=
        Libraries.Space_Of (Libraries.Library'Class (L));
   begin
      Check ("a PDS models its space", S.Modelled, True);
      Check ("the structure carries its own level",
             S.Level, Libraries.Space_Level);
      Check ("the allocation unit is given beside the numbers, not folded in",
             S.Unit_Octets > 0, True);
      Check ("and the numbers are octets",
             S.Allocated_Octets,
             Libraries.PDS.Allocated_Clusters (L) * S.Unit_Octets);
      Check ("used and wasted are counted the same way",
             S.Used_Octets + S.Free_Octets <= S.Allocated_Octets, True);
   end;

   ------------------------------------------------------------------
   --  A member that will not fit is refused before anything is
   --  written, and the refusal says what would make room.
   ------------------------------------------------------------------
   declare
      L     : Libraries.PDS.Handle := Libraries.PDS.Open (Lib_Path);
      Units : constant Volume_Geometry.Units :=
        Volume_Geometry.Of_Path (Lib_Path);

      procedure Try_Add (Octets : Natural) is
      begin
         Libraries.Add_Member
           (Libraries.Library'Class (L), "GAMMA", Filling (Octets), Plain);
      end Try_Add;
   begin
      Libraries.PDS.Set_Allocated_Clusters (L, 1);
      Try_Add (3 * Units.Cluster_Octets);
      Failed_To_Raise ("a member larger than the allocation is refused");
   exception
      when E : Libraries.PDS.Out_Of_Space =>
         declare
            Said : constant String := Diagnostics.Text_Of (E);
         begin
            Check_Said ("the refusal names the member", Said, "GAMMA");
            Check_Said ("and how many clusters it needs", Said, "3 clusters");
            Check_Said ("and what the library has", Said, "allocated");
            Check ("and nothing was written",
                   Libraries.Has_Member
                     (Libraries.Library'Class
                        (Libraries.PDS.Open (Lib_Path)), "GAMMA"),
                   False);
         end;
   end;

   ------------------------------------------------------------------
   --  An allocation stated in the old unit governs nothing: an entry
   --  file of level 1 stated sectors, and until somebody restates it
   --  in clusters the library says its allocation is stale rather
   --  than charging against a number in a unit it no longer uses.
   ------------------------------------------------------------------
   declare
      Old_Path   : constant String := Compose (Work, "OLD");
      Entry_File : File_Type;
   begin
      Create_Path (Old_Path);
      Create (Entry_File, Out_File, Compose (Old_Path, "PDSDIR"));
      Put_Line (Entry_File, "PDSDIR 1 allocated=4 dirblocks=1");
      Put_Line (Entry_File,
                "# member|version|modification|created|changed|initial|" &
                "current|modified|userid|recfm|lrecl|codepage|" &
                "codepage-origin|numbering");
      Close (Entry_File);

      declare
         L : constant Libraries.PDS.Handle := Libraries.PDS.Open (Old_Path);
      begin
         Check ("an allocation stated in sectors is stale",
                Libraries.PDS.Allocation_Stale (L), True);
         Check ("and a stale allocation models no space",
                Libraries.Space_Of (Libraries.Library'Class (L)).Modelled,
                False);
         Check ("so nothing is charged against it",
                Libraries.PDS.Used_Clusters (L), 0);
      end;
   end;

   Set_Exit_Status (if Any_Failed then 1 else 0);
end T_Space;
