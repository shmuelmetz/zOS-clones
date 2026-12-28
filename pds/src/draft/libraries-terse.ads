--  Libraries.Terse -- a data set packed by TRSMAIN or AMATERSE: the .trs that
--  mainframe material is shipped in.
--
--  DRAFT, 28 December 2026. Specification only; see draft/README.md.
--
--  WHAT THIS IS. One packed data set, written on the original to be restored
--  there, typically sent by FTP. It is not a wrapper around something else,
--  which is what the first draft of this specification said: AMATERSE packs a
--  partitioned data set directly, and a partitioned data set is a library. The
--  z/OS 3.1 documentation lists what it packs -- sequential data sets, which
--  VM TERSE can unpack; partitioned data sets, and PDSEs holding no program
--  objects; large format data sets; fixed and variable, blocked and
--  unblocked, spanned and unspanned records; and records with printer control
--  characters (*z/OS MVS Diagnosis: Tools and Service Aids*, "AMATERSE: Pack
--  and unpack a data set", read 28 December 2026).
--
--  So this class answers for two shapes, and says which it has:
--
--    a tersed PDS         a library: the members and the directory, packed
--                           together. STATISTICS: Native, in the original's
--                           own layout, as an unload's are (FORMATS.md 4.2)
--    a tersed sequential  one member, named by the data set. STATISTICS: None,
--      data set             because there is no directory in it at all
--
--  WHAT IT KEEPS THAT gz DOES NOT. The data set's attributes -- record
--  format, record length, block size -- in both shapes, because a terse was
--  written to restore a data set and not merely a file. The same data in a gz
--  would arrive knowing neither its format nor its length. These come through
--  the ordinary member attributes, not the statistics.
--
--  WHAT IS REFUSED. A PDSE holding program objects, which the manual's list
--  excludes: named in the message and not half read.
--
--  NESTING IS POSSIBLE, NOT USUAL. An XMIT file is itself a sequential data
--  set, so a terse of one would nest -- terse, then XMIT, then the unload --
--  and Inner handles it if it turns up. Nothing here assumes it is the common
--  case; the common cases are a data set tersed, or a data set transmitted.
--
--  THE TWO METHODS. TRSMAIN's and AMATERSE's (PACK and SPACK) are told apart
--  and named; a stream whose method this build cannot decompress is refused
--  with the method in the message, never read as though it were the other.
--
--  The header layout, the method flags and the attribute fields are not in
--  the page above and are to be found before any of this is written
--  (pds/FORMATS.md 5.2).
--
--  Written with LLM assistance from Claude (Opus 5) for the zOS-clones
--  project, 28 December 2026. An LLM is a tool, not an author.

with Members;
with Libraries.Filed;

package Libraries.Terse is

   type Handle (<>) is limited new Libraries.Filed.Base with private;

   --  Raises Not_A_Library when the header is not a terse header, naming the
   --  path and what was found; Malformed when the packed data ends early; and
   --  Not_A_Library again, with the reason named, for a PDSE holding program
   --  objects.
   function Open (Path : String) return Handle;

   overriding function Kind (A : Handle) return String;   --  "terse of pds"
   overriding function Cannot_Represent (A : Handle) return String;
   overriding procedure Load (A : in out Handle);

   --  Native for a tersed PDS, whose directory came with it; None for a
   --  tersed sequential data set, which has no directory to hold anything.
   overriding function Statistics_Held (A : Handle)
      return Statistics_Support;
   overriding function Statistics_Of_Format (A : Handle)
      return Statistics_Fidelity;
   overriding function Statistics_Mapping (A : Handle) return String;

   --  The data set's own attributes, kept by this format in both shapes.
   function Record_Format (A : Handle) return Members.Record_Format;
   function Record_Length (A : Handle) return Natural;
   function Block_Size (A : Handle) return Natural;

   --  Which shape this file holds: "pds", "pdse", "sequential", or "large".
   function Data_Set_Organization (A : Handle) return String;

   --  True for a tersed PDS or PDSE, False for a sequential data set: the one
   --  question a caller asks before expecting more than one member.
   function Holds_A_Library (A : Handle) return Boolean;

   --  "trsmain", "amaterse pack", "amaterse spack": named in a diagnostic
   --  where this build cannot decompress it.
   function Method (A : Handle) return String;

   --  Only for the uncommon nested case -- a tersed sequential data set that
   --  turns out to be an XMIT. Null otherwise, which is the normal answer.
   function Inner (A : Handle) return Library_Access;

private

   type Handle is limited new Libraries.Filed.Base with null record;

end Libraries.Terse;
