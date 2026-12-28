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

   --  The spelling the holder keeps for a member found caselessly.
   function Canonical_Name (L : Library; Name : String) return String
     is abstract;

   function Attributes (L : Library; Name : String)
      return Members.Member_Attributes is abstract;

   --  The member's octets, as the holder has them: no code page conversion
   --  here, which is the record I/O service's work.
   function Content (L : Library; Name : String) return String is abstract;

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
