--  Libraries.AWS -- a tape image in AWS format.
--
--  DRAFT, 28 December 2026. Specification only; see draft/README.md.
--
--  WHAT THIS IS. A file of tape blocks, each with a short header giving its
--  length and whether it ends a record, a file or the tape. It is how tapes
--  are carried between emulated mainframes, and what is on one is whatever
--  was written to the tape: labels, then one or more files, each of which may
--  be a sequential data set, an IEBCOPY unload, or a dump this project knows
--  nothing about.
--
--  STATISTICS: Inherited. A tape image records nothing of its own and loses
--  nothing of its own. Where a file on the tape is an unload, the statistics
--  are in that unload's directory entries and the answer is Native with
--  IEBCOPY's mapping (pds/FORMATS.md 4.2); where it is a sequential data set,
--  there is no directory and the answer is None. So the three statistics
--  functions report what was found on the tape, not what the format allows.
--
--  WHY A TAPE IS A LIBRARY AT ALL. A tape holding one unload is a library in
--  the only sense this project cares about: a holder of named members. A tape
--  holding several files is a holder of holders, which is a concatenation
--  (concatenations.ads) built from this -- so Open answers with the file asked
--  for, and the caller that wants all of them asks for each.
--
--  LABELS. A standard-labelled tape names its data sets in its labels, and
--  those names are read, because they name the libraries. An unlabelled tape
--  has only file numbers, and then a library is named by its number.
--
--  Written with LLM assistance from Claude (Opus 5) for the zOS-clones
--  project, 28 December 2026. An LLM is a tool, not an author.

with Libraries.Filed;

package Libraries.AWS is

   type Handle (<>) is limited new Libraries.Filed.Base with private;

   --  Open one file of the tape: the first by default, or the one named, or
   --  the one numbered. Raises Malformed when a block header is not an AWS
   --  header, naming the offset, and Not_Found when the tape has no such
   --  file.
   function Open (Path : String; File_Number : Positive := 1) return Handle;
   function Open (Path : String; Data_Set : String) return Handle;

   overriding function Kind (A : Handle) return String;   --  "aws"
   overriding function Cannot_Represent (A : Handle) return String;
   overriding procedure Load (A : in out Handle);

   --  Inherited: whatever the file on the tape turned out to be.
   overriding function Statistics_Held (A : Handle)
      return Statistics_Support;
   overriding function Statistics_Of_Format (A : Handle)
      return Statistics_Fidelity;
   overriding function Statistics_Mapping (A : Handle) return String;

   --  What this file on the tape is: "iebcopy", "sequential", or "unknown"
   --  where the first blocks match nothing this project reads. A diagnostic
   --  names it rather than guessing.
   function Content_Kind (A : Handle) return String;

   --  How many files the tape holds, and whether it is labelled, for a
   --  caller building a concatenation of them.
   function File_Count (A : Handle) return Natural;
   function Labelled (A : Handle) return Boolean;

private

   type Handle is limited new Libraries.Filed.Base with null record;

end Libraries.AWS;
