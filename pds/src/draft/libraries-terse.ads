--  Libraries.Terse -- a file written by TRSMAIN or AMATERSE: the mainframe's
--  own compressed stream, the .trs that material actually arrives in.
--
--  DRAFT, 28 December 2026. Specification only; see draft/README.md.
--
--  WHAT THIS IS. One compressed stream holding a data set as it stood,
--  written on the original to be restored there. It is how a file from the
--  CBT tape, a vendor's package or a dump sent for diagnosis is shipped, and
--  very often what is inside is an XMIT of an IEBCOPY unload. The wrappers
--  nest, and this class composes rather than special-casing them:
--
--     SOMEFILE.trs -> terse -> XMIT -> unload -> the members
--
--  so Inner gives the next class in that chain and each one does its own
--  part.
--
--  STATISTICS: Inherited. The compression records none of its own and loses
--  none: where the stream holds an unload, the statistics are the unload's
--  directory entries, read as pds/FORMATS.md 4.2 says, and where it holds a
--  sequential data set there is no directory and no statistic to have.
--
--  WHAT IT CARRIES THAT gz DOES NOT. The data set's own attributes -- record
--  format, record length, block size -- because a terse was written to
--  restore a data set and not merely a file. So a tersed sequential data set
--  yields one member that knows its record format and length, where the same
--  data in a gz would know neither. Those come through the ordinary member
--  attributes, not through the statistics.
--
--  THE TWO METHODS. TRSMAIN's and AMATERSE's (PACK and SPACK) are told apart
--  and named; a stream whose method this build cannot decompress is refused
--  with the method in the message, never read as though it were the other.
--
--  The header layout, the method flags and the attribute fields are to be
--  verified against *z/OS MVS Diagnosis: Tools and Service Aids* before any
--  of this is written (pds/FORMATS.md 5.2).
--
--  Written with LLM assistance from Claude (Opus 5) for the zOS-clones
--  project, 28 December 2026. An LLM is a tool, not an author.

with Members;
with Libraries.Filed;

package Libraries.Terse is

   type Handle (<>) is limited new Libraries.Filed.Base with private;

   --  Raises Not_A_Library when the header is not a terse header, naming the
   --  path and what was found, and Malformed when the stream ends inside the
   --  compressed data.
   function Open (Path : String) return Handle;

   overriding function Kind (A : Handle) return String;   --  "terse of xmit"
   overriding function Cannot_Represent (A : Handle) return String;
   overriding procedure Load (A : in out Handle);

   --  Inherited: whatever was tersed.
   overriding function Statistics_Held (A : Handle)
      return Statistics_Support;
   overriding function Statistics_Of_Format (A : Handle)
      return Statistics_Fidelity;
   overriding function Statistics_Mapping (A : Handle) return String;

   --  The data set's attributes, which this format keeps even for a
   --  sequential data set.
   function Record_Format (A : Handle) return Members.Record_Format;
   function Record_Length (A : Handle) return Natural;
   function Block_Size (A : Handle) return Natural;

   --  "trsmain", "amaterse pack", "amaterse spack": named in a diagnostic
   --  where this build cannot decompress it.
   function Method (A : Handle) return String;

   --  What was found inside: "xmit", "iebcopy", "sequential", or "unknown".
   function Inner_Kind (A : Handle) return String;
   function Inner (A : Handle) return Library_Access;

private

   type Handle is limited new Libraries.Filed.Base with null record;

end Libraries.Terse;
