--  Libraries -- the abstract class every holder of members implements.
--
--  WHAT THIS IS. The interface a directory library, a tar, a zip, an
--  IEBCOPY unload and a concatenation all implement: how many members a
--  holder has, their names, whether it has a given one, a member's
--  attributes and its octets, what the format cannot represent, and what
--  space the holder accounts for. A caller that works on members works
--  through this and never on a format.
--
--  WHY IT IS CALLED A LIBRARY AND NOT A SOURCE (Shmuel, 27 December 2026):
--  "how does sources make sense? a library has multiple members with non
--  picked out. a source would be a specific member." Just so, and the first
--  name was wrong. The two ideas are:
--
--    a CONTAINER holds named members with none picked out -- a library, an
--      archive of any format, a concatenation of them. You search it.
--    a SOURCE is one member, picked out: what a program opens and reads
--      records from. See sources.ads.
--
--  This is the container. Each concrete kind knows only its own format --
--
--    Libraries.Library        a directory, the working form (framework.md 4.1)
--    Libraries.Filed.Handle         abstract; Libraries.Tar.Handle and its siblings
--    Streams.Handle        a plain file: a container of exactly one member
--    Concatenations.Chain     an ordered list of any of the above, itself one
--
--  Nothing above this class knows which kind it is talking to, so a
--  concatenation may mix a directory, a tar, a zip and an IEBCOPY unload, and
--  may contain another concatenation.
--
--  Written by Claude (Opus 5) for the zOS-clones project.

with Members;

package Libraries is

   type Library is limited interface;

   --  One access type for the class, declared here so that every holder and
   --  every caller uses the same one: a concatenation keeps its parts as
   --  these, and converting between access types of different lifetimes is
   --  what an accessibility check exists to stop.
   type Library_Access is access all Library'Class;

   --  What this kind is, for a diagnostic: "library", "tar", "zip",
   --  "concatenation". Not a switch for callers to branch on.
   function Kind (L : Library) return String is abstract;

   --  What the format cannot hold, named plainly, so that a caller writing to
   --  it can say what will be lost instead of guessing: "statistics, code
   --  pages" for tar, "" for a directory library.
   function Cannot_Represent (L : Library) return String is abstract;

   --  WHETHER THE FORMAT CAN KEEP ISPF STATISTICS, AND HOW (Shmuel,
   --  28 December 2026: "some, e.g., iebcopy, can carry ispf statistics, but
   --  others, e.g., directory, 7z, cannot. for those formats with A support,
   --  define mappings").
   --
   --  Cannot_Represent says what is lost in words, for a person. This says
   --  it in a form a program can act on before it writes: a copy utility
   --  asks here, and warns, or refuses, or picks another format, instead of
   --  discovering the loss after the fact.
   type Statistics_Support is
     (None,          --  nowhere in the format to put them: 7z, a bare
                     --  directory, a plain tar. Reading gives nothing and
                     --  writing drops them.
      Native,        --  the format's own fields hold them, as the original
                     --  wrote them: an IEBCOPY unload, an XMIT, this
                     --  project's own library format.
      By_Extension,  --  the format has room for data of a vendor's own, and
                     --  this project defines what goes there: a pax header
                     --  in a tar, an extra field in a zip. Written by us,
                     --  read by us, ignored by everything else.
      Inherited);    --  the holder keeps no statistics itself and passes
                     --  through whatever it contains: a tape image of an
                     --  unload, a compressed archive, a concatenation.

   function Statistics_Held (L : Library) return Statistics_Support
     is abstract;

   --  Field by field, because support is not all or nothing: a format may
   --  keep the version and lose the line counts, or keep a date to the day
   --  where ISPF keeps it to the second.
   type Statistic_Field is
     (Version_Number, Modification_Number,
      Created_Date, Changed_Date, Changed_Time,
      Initial_Line_Count, Current_Line_Count, Modified_Line_Count,
      Userid);

   type Field_Fidelity is
     (Absent,     --  the format has no room for it; it is lost on a write
      Kept,       --  stored and read back as it was
      Narrowed,   --  stored with less precision or range than ISPF's own
      Derived);   --  not stored, but computable from what is: a line count
                  --  from the member's records, say

   type Statistics_Fidelity is array (Statistic_Field) of Field_Fidelity;

   All_Absent : constant Statistics_Fidelity := [others => Absent];
   All_Kept   : constant Statistics_Fidelity := [others => Kept];

   function Statistics_Of_Format (L : Library) return Statistics_Fidelity
     is abstract;

   --  Where each statistic actually goes in this format, in words, for the
   --  documentation and for a diagnostic: "pax header keywords
   --  ZOSCLONES.version, ...". Empty where Statistics_Held is None.
   function Statistics_Mapping (L : Library) return String is abstract;

   --  Space, in octets, because the octet is the only unit a concatenation
   --  can share: its parts may sit on different file systems, each
   --  allocating in clusters of its own size, and a part that is a tar, a
   --  zip or a plain file allocates nothing of its own at all. Each holder
   --  gives its own allocation unit beside the numbers rather than folding
   --  it into them, so that a caller can say "three clusters of 4096" for
   --  one part and "no allocation of its own" for the next (Shmuel, 28
   --  December 2026: "it's an allocation and chaining issue, not just
   --  quota"). A holder that models no space answers Modelled => False,
   --  and its other fields are then 0.
   --  The level of this structure, carried in it, by the same rule.
   Space_Level : constant := 1;

   type Space is record
      Level            : Positive := Space_Level;
      Modelled         : Boolean := False;
      Unit_Octets      : Natural := 0;   --  0 where the holder allocates none
      Allocated_Octets : Natural := 0;
      Used_Octets      : Natural := 0;
      Wasted_Octets    : Natural := 0;
      Free_Octets      : Natural := 0;
   end record;

   function Space_Of (L : Library) return Space is abstract;

   function Member_Count (L : Library) return Natural is abstract;

   --  Members in the holder's own order. For a concatenation that is the
   --  search order, with a name that appears twice reported once, from the
   --  part that wins.
   function Member_Name (L : Library; Index : Positive) return String
     is abstract;

   --  Names are matched caselessly, because the deployment target's file
   --  system is unknown and JFS and FAT32 fold case.
   function Has_Member (L : Library; Name : String) return Boolean is abstract;

   --  The spelling the holder keeps for a member found caselessly. Raises
   --  Not_Found where the library has no such member, as Attributes and
   --  Content do: a caller that wants to know whether a member is there asks
   --  Has_Member, and one that has asked already is not made to check an
   --  empty string as well. Written down 30 December 2026 -- the bodies had
   --  always raised, and the contract had not said so.
   function Canonical_Name (L : Library; Name : String) return String
     is abstract;

   function Attributes (L : Library; Name : String)
      return Members.Member_Attributes is abstract;

   --  The member's octets, as the holder has them: no code page conversion
   --  here, which is the record I/O service's work.
   function Content (L : Library; Name : String) return String is abstract;

   ------------------------------------------------------------------
   --  Writing
   ------------------------------------------------------------------
   --
   --  A LIBRARY IS WRITTEN THROUGH THIS CLASS (Shmuel, 28 December 2026:
   --  "The abstract container class supports write"). Holding named members
   --  is what the class is about, and putting a member in, changing one and
   --  taking one out are operations on that, not peculiarities of the
   --  simulated PDS. A caller with a Library_Access writes without knowing
   --  which format it has -- which is what lets a concatenation direct a
   --  write at the part the model says it belongs to, and what will let a
   --  format that can be written (an IEBCOPY unload, a tar we produce
   --  ourselves) be written by the same code that writes a PDS.
   --
   --  A FORMAT THAT CANNOT TAKE A WRITE SAYS SO, and says it the same way
   --  every time: Writable answers False and the three operations raise
   --  Not_Writable with the format named. That is a property of the format,
   --  not of the caller; a caller that means to write asks first, and gets a
   --  refusal it can report rather than a surprise.
   function Writable (L : Library) return Boolean is abstract;

   --  Put a member in. The name must be a member name (member_names.ads)
   --  and must not be there already. Raises Already_Exists, Not_Writable, or
   --  whatever the format raises when it is out of room -- and writes
   --  nothing when it raises.
   procedure Add_Member
     (L       : in out Library;
      Name    : String;
      Content : String;
      A       : Members.Member_Attributes) is abstract;

   --  Change a member's content, keeping its name. Raises Not_Found or
   --  Not_Writable.
   procedure Replace_Member
     (L       : in out Library;
      Name    : String;
      Content : String;
      A       : Members.Member_Attributes) is abstract;

   --  Take a member out, with whatever the format keeps beside it. Raises
   --  Not_Found or Not_Writable.
   procedure Delete_Member (L : in out Library; Name : String) is abstract;

   --  Make the writes permanent where the format keeps anything apart from
   --  the members themselves, such as the PDS's entry file. A format with
   --  nothing of the sort does nothing here, and a caller always calls it:
   --  whether there is anything to do is the format's business.
   procedure Save (L : in out Library) is abstract;

   --  Raised by a format that cannot take a write. Text: what was asked,
   --  and the format that cannot do it.
   Not_Writable : exception;

   --  Raised by any implementation when the member is not there. The message
   --  names the member and the holder.
   --  Raised when a path is not a library of the kind asked for. Text: the
   --  path, and what it is instead.
   Not_A_Library : exception;

   Not_Found : exception;

   --  Raised when the holder itself cannot be understood: a malformed
   --  directory entry file, a truncated archive. The message says where.
   Malformed : exception;

end Libraries;
