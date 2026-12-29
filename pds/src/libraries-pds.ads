--  Libraries.PDS -- the working form of a partitioned data set: its members
--  are files of the file system, and a directory of the file system names
--  them.
--
--  HOW THE TWO STRUCTURES LINE UP. A partitioned data set has two parts: a
--  directory, which names the members and records what is known about each,
--  and the members themselves, which hold the data. A file system is built
--  the same way. A directory is not a container -- it holds no data and no
--  member is inside it -- it is the part of the volume that names things and
--  says where they are; the members' data sit in the volume's own space,
--  reached through those names.
--
--  So the mapping is part for part. Given the path of a directory, this
--  package presents:
--
--    the data set  = that directory together with the files it names, which
--      is what a caller means by C:\work\MYLIB or /home/me/mylib;
--    the members    = those files, one to a member. MYLIB\PARSER names the
--      member PARSER, so any tool on the machine can read, edit or copy it:
--      nothing is packed, encoded or hidden, which is the point of this form
--      and the reason the editor and the utilities work in it
--      (framework.md 4.1);
--    the data set's directory = the file system's directory entries, which
--      carry the names, plus the entry file described next, which carries
--      everything else a PDS directory entry holds.
--
--  WHAT A DIRECTORY ENTRY HAS NO ROOM FOR. A file system's entry keeps a
--  name, a size and a few dates. A PDS directory entry keeps the ISPF
--  statistics (created, changed, version, lines), the record format and
--  length, the code page, the numbering, and the data set keeps its
--  allocation. None of that fits, so it is kept in one text file among the
--  members, named PDSDIR -- upper case and without an extension, so that it
--  is found alike on a caseless file system. This package reads that file
--  whole and rewrites it whole. It is the rest of the data set's directory,
--  and the only file in the library that is not a member.
--
--  A member may also carry its record format, length and code page in its
--  own extended attribute, which is how a member arrives on its own, copied
--  in from elsewhere. Both are read; the entry file wins where the two
--  disagree, because it is the data set's own record and the attribute may
--  have come from anywhere.
--
--  WHERE IT SITS. One concrete kind of Libraries.Library, the abstract
--  holder of members (libraries.ads); the other kinds so far hold their
--  members inside a single file (libraries-filed.ads) and allocate nothing
--  of their own.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026,
--  from the specification in framework.md section 4.1. Specification by
--  Seymour J. Metz (Shmuel).

with Members;

package Libraries.PDS is

   --  The name of the directory entry file inside a library. Upper case, no
   --  extension: it must be found alike on a caseless file system.
   Directory_Entry_Name : constant String := "PDSDIR";

   type Handle (<>) is limited new Library with private;

   --  Raised when the path is not a directory, or cannot be read. A member
   --  that is not there raises Not_Found, and an entry file that
   --  cannot be understood Malformed, so that a caller holding a
   --  Source'Class need know only the class's exceptions.
   --  Open a library. Members are the files in the directory, the entry file
   --  excepted; attributes come from the entry file where it names them, and
   --  from each member's own extended attribute where the entry file is
   --  silent. A library with no entry file is not an error: its members
   --  simply have no statistics yet.
   function Open (Path : String) return Handle;

   --  What the LIBRARY carries, beside what each member carries (Shmuel,
   --  25 and 28 December 2026: "library carries default record length",
   --  "library: generations, statistics").
   --
   --  The default record length is the length a member has when its own
   --  entry records none: a library of FB 80 members states 80 once instead
   --  of eighty times. 0 means the library states none either, and then a
   --  member's length is simply not known -- it is not invented.
   function Default_Length (L : Handle) return Natural;
   procedure Set_Default_Length (L : in out Handle; Length : Natural);

   --  How many generations of a member the library keeps, the current one
   --  included (Shmuel, 28 December 2026: "part of a library definition is
   --  how many generations to keep"). 1 keeps only the current one, and so
   --  does 0, which means the library's definition says nothing: a library
   --  that was never told to keep generations keeps none, rather than
   --  keeping some number nobody chose.
   --
   --  Replacing a member in a library that keeps more than one puts the
   --  copy that was current into generation 1, moves what was there down,
   --  and rolls off whatever falls past the number kept. Deleting a member
   --  deletes its generations with it: they are the member's history, not
   --  the library's.
   function Maximum_Generations (L : Handle) return Natural;
   procedure Set_Maximum_Generations (L : in out Handle; Kept : Natural);

   --  A member's length: its own where it records one, else the library's
   --  default, else 0. This is the answer a reader wants, and working it out
   --  here keeps every caller from repeating the rule.
   function Length_Of (L : Handle; Name : String) return Natural;

   ------------------------------------------------------------------
   --  Space, and the members that use it
   ------------------------------------------------------------------
   --
   --  Shmuel's requirements of 25 December 2026 ask for a "data structure
   --  for deleting/inserting/replacing" and for "space reuse"; his ruling of
   --  the 28th puts line operations in the editors' workspace and leaves
   --  these, the member-level ones, here.
   --
   --  DESIGN (Claude, 28 December 2026, framework.md 4.1): the space is
   --  simulated, not merely the directory. A partitioned data set is written
   --  in sectors into an allocation that does not grow when a member is
   --  deleted: the entry goes, the data space does not come back, and only a
   --  compress reclaims it. ISPF and Wylbur users meet that behavior as
   --  "out of space" in the middle of a save and as the compress that cures
   --  it, so a simulation that always had room would not be exercising the
   --  same code the real one does. A library may also be told to reclaim at
   --  once, as a PDSE does.
   --
   --  Space is simulated only when the library states a sector size and an
   --  allocation; a library that states neither is unlimited here, and the
   --  counts below answer 0, meaning "not modelled" rather than "none".
   --
   --  Used space is DERIVED, from the size of the members' files; waste is
   --  RECORDED, in the entry file, because a member that is gone leaves
   --  nothing to count (pds/REQUIREMENTS.md, "What is not magic").

   --  How a library treats the space of a member deleted or replaced.
   --
   --  Shmuel, 28 December 2026: "compress is a sign that you designed the
   --  wrong data structure". He is right, and the default has changed: this
   --  library's own structure keeps the freed clusters in a free list and
   --  hands them to the next member that needs them, so nothing has to be
   --  compacted and no user has to be told to run a utility to get back
   --  space that was never anybody else's.
   --
   --  Emulate_Compress remains, and is not the structure: it is a mode for
   --  reproducing the original's arithmetic, so that a test, or a user
   --  measuring a real data set against this one, can watch the space go
   --  and come back as it does there. Nothing in the implementation depends
   --  on it, and nothing new should be written that needs it.
   type Reuse_Policy is
     (Reuse_At_Once,       --  the structure: a free list, reused at once
      Emulate_Compress);   --  the original's behavior, for fidelity only

   --  THE UNIT IS THE SECTOR, AND IT IS THE VOLUME'S (Shmuel, 28 December
   --  2026: "BLKSIZE has no relevance on PC, and the natural unit for DASD
   --  I/O on a PC is a sector"; then, when the first attempt renamed the
   --  words and left the model alone, "You did *NOT* change to sectors. Look
   --  up sector in a PC context").
   --
   --  Two corrections, and only the first was about a word. A block is a
   --  record-blocking unit -- BLKSIZE, how many records go into one physical
   --  write -- which has no relevance on a PC and no input to this software;
   --  space is what the device and its file system allocate. And a sector is
   --  not a number anybody states: it is the smallest unit the device reads
   --  or writes, 512 octets or 4096, fixed by the device, with the file
   --  system allocating in clusters of whole sectors and a file occupying
   --  whole clusters however few octets it holds. So the geometry is READ
   --  from the volume the library sits on (volume_geometry.ads), and what a
   --  library may state is its allocation, which is a simulated quota and
   --  nobody's device property. The directory is still counted in directory
   --  blocks, because a partitioned data set's directory really is allocated
   --  in 256-octet blocks.
   function Sector_Octets (L : Handle) return Natural;
   function Cluster_Octets (L : Handle) return Natural;

   --  What the volume the library sits on allocates in today, which is the
   --  library's own unit only while it has not been moved. 0 where the
   --  volume could not be asked.
   function Volume_Cluster_Octets (L : Handle) return Natural;

   --  Sectors allocated to the data, 0 where the library states none, which
   --  means "unlimited here" rather than "no room". A real allocation on the
   --  original is in tracks and cylinders above the sector, and a caller that
   --  cares converts: this package will not pretend to a geometry no file
   --  system has.
   function Allocated_Clusters (L : Handle) return Natural;

   --  Whether this library's allocation is stated in the old unit: an
   --  entry file of level 1 stated sectors, and until somebody restates it
   --  in clusters it governs nothing.
   function Allocation_Stale (L : Handle) return Boolean;
   procedure Set_Allocated_Clusters (L : in out Handle; Clusters : Natural);

   --  Directory blocks, as a partitioned data set is allocated them, 0 where
   --  the library states none. A directory block holds 256 octets, and an
   --  entry costs twelve plus the thirty of ISPF's statistics where a member
   --  has them -- so a library of members with statistics holds fewer
   --  members in the same directory, which is the behavior users meet.
   function Directory_Blocks (L : Handle) return Natural;
   procedure Set_Directory_Blocks (L : in out Handle; Blocks : Natural);

   function Reuse (L : Handle) return Reuse_Policy;
   procedure Set_Reuse (L : in out Handle; Policy : Reuse_Policy);

   --  Where the space has gone. Used is derived from the members' sizes;
   --  wasted is what deletion and replacement left behind and a compress
   --  would reclaim; free is what is left of the allocation.
   function Used_Clusters (L : Handle) return Natural;
   function Wasted_Clusters (L : Handle) return Natural;
   function Free_Clusters (L : Handle) return Natural;

   --  How many octets of directory the entries take, and how much there is.
   function Directory_Octets_Used (L : Handle) return Natural;
   function Directory_Octets (L : Handle) return Natural;

   --  Sectors a member of this many octets would take: whole clusters, as on
   --  the volume, expressed in the clusters they come to.
   function Clusters_For (L : Handle; Octets : Natural) return Natural;

   --  Add a member. The name must be a member name (member_names.ads) and
   --  must not already be in the library; the content is written as it is
   --  given, and the attributes are recorded. Raises Already_Exists,
   --  Out_Of_Space or Directory_Full, and writes nothing when it raises.
   overriding procedure Add_Member
     (L       : in out Handle;
      Name    : String;
      Content : String;
      A       : Members.Member_Attributes);

   --  Replace a member's content, keeping its name. The old space becomes
   --  waste, or free at once, by the library's policy. Raises Not_Found.
   overriding procedure Replace_Member
     (L       : in out Handle;
      Name    : String;
      Content : String;
      A       : Members.Member_Attributes);

   --  Delete a member: the entry goes and the file goes. The space follows
   --  the library's policy. Raises Not_Found.
   overriding procedure Delete_Member (L : in out Handle; Name : String);

   --  A member's generations: how many are kept beside the current copy,
   --  and what one of them holds. Generation 1 is the copy that was current
   --  before the last replacement, 2 the one before that. The current copy
   --  is Content, as always, and is not a generation.
   function Generation_Count (L : Handle; Name : String) return Natural;
   function Generation_Content (L : Handle; Name : String; Back : Positive)
      return String;

   --  Make a generation current again, as ISPF's recovery does: what is
   --  current goes to generation 1 and the chosen generation comes back.
   --  Raises No_Such_Generation where that generation is not kept.
   procedure Recover_Generation
     (L : in out Handle; Name : String; Back : Positive);

   --  Raised by Generation_Content and Recover_Generation. Text: the member,
   --  which generation was asked for and how many it keeps.
   No_Such_Generation : exception;

   --  Reclaim the waste, as IEBCOPY's COPY to itself does. Answers the
   --  CLUSTERS reclaimed -- the unit a library is counted in. On a library
   --  that reclaims at once there is never anything to do, and this answers 0
   --  rather than complaining.
   function Compress (L : in out Handle) return Natural;

   --  Raised by Add_Member. Text: the name, and that the library has it.
   Already_Exists : exception;

   --  Raised when the data space will not hold the member. Text: what was
   --  needed, what is free, what is wasted, and -- this is the part a user
   --  acts on -- whether a compress would make room.
   Out_Of_Space : exception;

   --  Raised when the directory will not hold another entry. Text: the
   --  octets needed and free, and that statistics cost thirty of them.
   Directory_Full : exception;

   --  The class's operations.
   overriding function Kind (L : Handle) return String;
   overriding function Cannot_Represent (L : Handle) return String;

   --  This form keeps every statistic, in the entry file among the members
   --  (PDSDIR), because a file system's own directory entry has no room for
   --  them. That is a place of this project's making, which is what
   --  By_Extension says: a directory read by anything else carries none, and
   --  a library written here is read back whole. The mapping is in
   --  pds/FORMATS.md.
   overriding function Statistics_Held (L : Handle) return Statistics_Support;
   overriding function Statistics_Of_Format (L : Handle)
      return Statistics_Fidelity;
   overriding function Statistics_Mapping (L : Handle) return String;
   --  The space in octets, for a caller that must put this library beside
   --  others -- a concatenation -- where the cluster differs from part to
   --  part and only the octet is shared.
   overriding function Space_Of (L : Handle) return Libraries.Space;

   overriding function Member_Count (L : Handle) return Natural;
   overriding function Member_Name (L : Handle; Index : Positive)
      return String;
   overriding function Has_Member (L : Handle; Name : String) return Boolean;
   overriding function Canonical_Name (L : Handle; Name : String)
      return String;
   overriding function Attributes (L : Handle; Name : String)
      return Members.Member_Attributes;
   overriding function Content (L : Handle; Name : String) return String;

   --  A PDS is the format that can be written here. Its Add_Member,
   --  Replace_Member, Delete_Member and Save above are the class's writing
   --  operations (libraries.ads, "Writing"), so a caller holding a
   --  Library_Access writes to a PDS without knowing that it is one.
   overriding function Writable (L : Handle) return Boolean is (True);


   --  A library's own: the path of a member's file, for the record I/O
   --  service to open, and the writing an archive cannot do.
   function Member_Path (L : Handle; Name : String) return String;

   --  Set a member's attributes in the library's own copy of the directory.
   --  Nothing reaches the disk until Save.
   procedure Set_Attributes
     (L : in out Handle; Name : String; A : Members.Member_Attributes);

   --  Rewrite the entry file whole, through a temporary file renamed over
   --  the old one: a directory half written is a library nobody can open.
   overriding procedure Save (L : in out Handle);

   --  True when Save has something to write.
   function Modified (L : Handle) return Boolean;

private

   type Name_Access is access String;

   type Member_Record is record
      Name     : Name_Access;
      Attr     : Members.Member_Attributes;
      In_Entry : Boolean := False;   --  the entry file named it
      On_Disk  : Boolean := False;   --  a file of that name exists
   end record;

   type Member_Array is array (Positive range <>) of Member_Record;
   type Member_Array_Access is access Member_Array;

   type Handle (Path_Length : Natural) is
     limited new Library with record
      Path    : String (1 .. Path_Length);
      Entries : Member_Array_Access;
      Used    : Natural := 0;
      Dirty   : Boolean := False;
      --  What the library itself carries (see Default_Length above).
      Default_Len : Natural := 0;
      Max_Gens    : Natural := 0;
      --  The space (see "Space, and the members that use it" above).
      Device_Sector : Natural := 0;  --  the device's, read, and 0 where
                                     --  there is no device to ask
      Cluster_Size  : Natural := 0;  --  THIS LIBRARY'S allocation unit:
                                     --  the cluster of the volume it was
                                     --  created on, recorded in the header
                                     --  and carried with it
      Volume_Cluster : Natural := 0; --  what the volume it is on today
                                     --  allocates in, read, for reporting
      Allocation    : Natural := 0;  --  clusters, stated by the library
      Dir_Blocks    : Natural := 0;
      Waste         : Natural := 0;  --  recorded: deletion leaves no trace
      Policy        : Reuse_Policy := Reuse_At_Once;

      --  The entry file this handle was read from stated its allocation in
      --  sectors, which only an entry file of level 1 did. The number cannot
      --  be converted -- the sector it was stated in was the one that volume
      --  presented at the time -- so the allocation is carried as it stands,
      --  reported as stale, and the space it governs is not modelled until
      --  somebody restates it in clusters.
      Allocation_Stated_In_Sectors : Boolean := False;

      --  An entry file of level 2 or less named a generation by its position
      --  (ALPHA.G01 was the newest) and every push shifted them all down. A
      --  library read from such a file is read that way and converted at the
      --  first write; from level 3 the number rises with each generation
      --  made and nothing is ever shifted.
      Positional_Generations : Boolean := False;
   end record;

end Libraries.PDS;
