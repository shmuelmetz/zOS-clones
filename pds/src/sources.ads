--  Sources -- the abstract class every holder of members implements.
--
--  Shmuel, 27 December 2026: "archives are archives; who creates them is
--  irrelevant. This is a use case for subclassing", then "abstract class with
--  a concrete subclass for each archive type", and "support concatenating
--  different archive types".
--
--  So: this interface settles what any holder of members does, and each
--  concrete kind knows only its own format --
--
--    Libraries.Library        a directory, the working form (framework.md 4.1)
--    Archives.Archive         abstract; Archives.Tar.Handle and its siblings
--    Concatenations.Chain     an ordered list of any of the above, itself one
--
--  Nothing above this interface knows which kind it is talking to, so a
--  concatenation may mix a directory, a tar, a zip and an IEBCOPY unload, and
--  may contain another concatenation.
--
--  Written by Claude (Opus 5) for the zOS-clones project.

with Members;

package Sources is

   type Source is limited interface;

   --  One access type for the class, declared here so that every holder and
   --  every caller uses the same one: a concatenation keeps its parts as
   --  these, and converting between access types of different lifetimes is
   --  what an accessibility check exists to stop.
   type Source_Access is access all Source'Class;

   --  What this kind is, for a diagnostic: "library", "tar", "zip",
   --  "concatenation". Not a switch for callers to branch on.
   function Kind (S : Source) return String is abstract;

   --  What the format cannot hold, named plainly, so that a caller writing to
   --  it can say what will be lost instead of guessing: "statistics, code
   --  pages" for tar, "" for a directory library.
   function Cannot_Represent (S : Source) return String is abstract;

   function Member_Count (S : Source) return Natural is abstract;

   --  Members in the holder's own order. For a concatenation that is the
   --  search order, with a name that appears twice reported once, from the
   --  part that wins.
   function Member_Name (S : Source; Index : Positive) return String
     is abstract;

   --  Names are matched caselessly, because the deployment target's file
   --  system is unknown and JFS and FAT32 fold case.
   function Has_Member (S : Source; Name : String) return Boolean is abstract;

   --  The spelling the holder keeps for a member found caselessly.
   function Canonical_Name (S : Source; Name : String) return String
     is abstract;

   function Attributes (S : Source; Name : String)
      return Members.Member_Attributes is abstract;

   --  The member's bytes, as the holder has them: no code page conversion
   --  here, which is the record I/O service's work.
   function Content (S : Source; Name : String) return String is abstract;

   --  Raised by any implementation when the member is not there. The message
   --  names the member and the holder.
   Not_Found : exception;

   --  Raised when the holder itself cannot be understood: a malformed
   --  directory entry file, a truncated archive. The message says where.
   Malformed : exception;

end Sources;
