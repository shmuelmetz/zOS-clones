--  Volume_Geometry -- the operating-system layer for a volume's units of
--  space.
--
--  WHAT THIS IS. One function, Of_Path, which answers for the volume holding
--  a given path with:
--
--    the cluster size, in octets -- how much space the file system hands out
--      at a time, so that a file of one octet occupies a whole cluster and a
--      file of a cluster and one octet occupies two;
--    the device sector size, in octets -- the smallest amount the hardware
--      itself reads or writes, 512 or 4096, and 0 where the volume has no
--      device to ask, as a tmpfs or a network share has none.
--
--  Both are read from the system, never stated by a caller. There is a body
--  for each platform, chosen when the program is built (BUILD.md), and
--  nothing above this layer is conditional.
--
--  WHO USES IT, AND FOR WHAT. Libraries.PDS, when a library is created: the
--  cluster size it reads then becomes that library's own allocation unit,
--  recorded in the library and carried with it thereafter, and every member
--  the library holds is charged in whole units of it. The sector size is
--  reported to a user and charged for nothing.
--
--  WHY THOSE TWO AND NOT A BLOCK SIZE (Shmuel, 28 December 2026):
--  "BLKSIZE has no relevance on PC, and the natural unit for DASD I/O on a
--  PC is a sector", and then, when the first attempt renamed the words and
--  left the model alone: "You did *NOT* change to sectors. Look up sector in
--  a PC context."
--
--  He was right. A sector is not a number a caller states. It is the smallest
--  unit the device reads or writes, fixed by the device: 512 octets, or 4096
--  on an Advanced Format drive, which may present 512-octet sectors to the
--  operating system (512e) while writing 4096 underneath. A file system
--  allocates in clusters -- Windows calls them allocation units -- each a
--  whole number of sectors, and a file occupies whole clusters however few
--  octets it holds. On the machine this was written on: 512-octet sectors,
--  4096-octet clusters, so eight sectors to the cluster and a one-octet file
--  costing 4096.
--
--  So the geometry is READ from the volume the library sits on, never stated
--  by the library (pds/REQUIREMENTS.md, "What is not magic": recorded data
--  are read where they are stored, derived data are computed, and nothing is
--  conjured). What a library may state is its allocation -- how much room it
--  is to have -- which is a simulated quota and nobody's device property.
--
--  There is one body per operating system, in src/posix and src/windows,
--  chosen by the TARGET_OS scenario variable of pds.gpr. No conditional code
--  above this line.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 28 December 2026.

package Volume_Geometry is

   --  The units of the volume holding a path.
   --
   --  Cluster_Octets is the file system's unit of allocation: what a file
   --  occupies whole, and so what a library is counted in (Shmuel, 28
   --  December 2026: "Count in clusters"). It is positive, because a volume
   --  that cannot say how it allocates raises Unknown rather than answering a
   --  made-up number.
   --
   --  Sector_Octets is the device's unit of transfer -- the octets it reads
   --  and writes -- and is 0 where there is no device to ask: a tmpfs, a
   --  procfs or an overlay, a network share, a driver that does not answer.
   --  It is information, not arithmetic: nothing is charged in sectors, so a
   --  volume without a device is still a volume whose space is modelled.
   --  That is the difference between the two fields, and the reason only one
   --  of them is required.
   --  The level of this structure, carried in it: his rule of 28 December
   --  2026, "in all visible major data structures, include an architectural
   --  level ... part of the structure itself". A caller that is handed a
   --  Units can see which shape it is in; level 1 is the cluster, the
   --  device sector, and nothing else.
   Units_Level : constant := 1;

   type Units is record
      Level          : Positive := Units_Level;
      Cluster_Octets : Positive;
      Sector_Octets  : Natural;
   end record;

   --  Raised when the volume cannot say how it allocates. The text names the
   --  path and what the operating system said.
   Unknown : exception;

   function Of_Path (Path : String) return Units;

   --  Whether the device behind the volume reported its sector.
   function Device_Known (U : Units) return Boolean is
     (U.Sector_Octets /= 0);

   --  The clusters a file of this size occupies, which is what it costs.
   function Clusters_Occupied (U : Units; Octets : Natural) return Natural is
     ((Octets + U.Cluster_Octets - 1) / U.Cluster_Octets);

   --  The octets a file of this size occupies: whole clusters, as on the
   --  volume. A file of no octets occupies none; one octet costs a cluster.
   function Octets_Occupied (U : Units; Octets : Natural) return Natural is
     (if Octets = 0 then 0
      else ((Octets + U.Cluster_Octets - 1) / U.Cluster_Octets)
           * U.Cluster_Octets);

end Volume_Geometry;
