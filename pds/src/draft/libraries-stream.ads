--  Libraries.Stream -- this project's own library format: one byte stream
--  holding the members, the directory that names them, and the free space.
--
--  DRAFT, 28 December 2026. Specification only: there is no body, this
--  directory is not on Source_Dirs, and nothing here is compiled. See
--  draft/README.md.
--
--  WHAT THIS IS. The format specified in pds/FORMAT.md: a library is one file
--  of the file system, charged in clusters, holding a metadata cluster, a
--  directory of entries in name order kept as a prefix B+-tree with B*
--  redistribution, and the members in extents of clusters, with a free list of
--  what is not in use. It is the form that keeps everything a partitioned data
--  set's directory entry keeps, because the entry is ours to define.
--
--  WHY IT IS NOT A Libraries.Filed.Base. A filed library (libraries-filed.ads)
--  is an archive someone else wrote: it is read whole, it allocates nothing of
--  its own, and it answers "space not modelled". This format allocates: it has
--  a cluster size it was created with, a free list, and members that grow and
--  are deleted, so it models space, rewrites parts of itself in place, and
--  answers Space_Of with real numbers. It is a sibling of Libraries.PDS, not
--  of Libraries.Tar: both are libraries that own their space, one keeping its
--  members as files of the file system and one keeping them inside a stream.
--
--  STATISTICS: Native. The directory entry's user data field holds them in the
--  layout of pds/FORMATS.md 4.1, with four octets to a line count and a flags
--  octet that keeps "not recorded" apart from zero. Nothing is lost and
--  nothing is narrowed.
--
--  Written with LLM assistance from Claude (Opus 5) for the zOS-clones
--  project, 28 December 2026. An LLM is a tool, not an author.

with Members;
with Volume_Geometry;

package Libraries.Stream is

   type Handle (<>) is limited new Library with private;

   --  Open an existing library. Raises Not_A_Library when the file is not one
   --  of these (the metadata cluster's level and signature say), naming the
   --  path and what was found instead; raises Malformed when the directory or
   --  the free list contradicts itself, naming the cluster.
   function Open (Path : String) return Handle;

   --  Create one. The cluster size is the volume's, read through
   --  Volume_Geometry and then carried in the metadata, because a library
   --  keeps the unit it was created with even when it is copied elsewhere.
   function Create
     (Path     : String;
      Clusters : Positive;
      Geometry : Volume_Geometry.Units) return Handle;

   overriding function Kind (L : Handle) return String;            --  "stream"
   overriding function Cannot_Represent (L : Handle) return String; --  ""

   --  Native, every field kept, mapped as pds/FORMATS.md 4.1 says.
   overriding function Statistics_Held (L : Handle)
      return Statistics_Support;
   overriding function Statistics_Of_Format (L : Handle)
      return Statistics_Fidelity;
   overriding function Statistics_Mapping (L : Handle) return String;

   overriding function Space_Of (L : Handle) return Space;
   overriding function Member_Count (L : Handle) return Natural;
   overriding function Member_Name (L : Handle; Index : Positive)
      return String;
   overriding function Has_Member (L : Handle; Name : String) return Boolean;
   overriding function Canonical_Name (L : Handle; Name : String)
      return String;
   overriding function Attributes (L : Handle; Name : String)
      return Members.Member_Attributes;
   overriding function Content (L : Handle; Name : String) return String;

   --  Writing, which the archive formats do not have: a member is written
   --  into extents taken from the free list, and its entry into the leaf the
   --  tree says, splitting the leaf where it is full.
   procedure Write
     (L    : in out Handle;
      Name : String;
      Data : String;
      Attr : Members.Member_Attributes);

   procedure Delete (L : in out Handle; Name : String);

   --  What the directory costs and how it is shaped, for pdsutil --space and
   --  for a test: the tree's depth, its clusters, and how full they are.
   function Directory_Clusters (L : Handle) return Natural;
   function Directory_Depth (L : Handle) return Natural;

private

   type Handle (<>) is limited new Library with null record;  --  to be written

end Libraries.Stream;
