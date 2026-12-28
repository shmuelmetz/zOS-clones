--  Libraries.Compressed -- gz, bz2, xz, Z: one compressed stream wrapping
--  something else.
--
--  DRAFT, 28 December 2026. Specification only; see draft/README.md.
--
--  WHAT THIS IS. Not an archive. A gz holds one stream of octets and no
--  directory at all; what makes MYLIB.tar.gz a library is the tar inside it,
--  not the gz. This class is therefore a wrapper: it decompresses, decides
--  what it has, and hands the work to the class for that format.
--
--  STATISTICS: Inherited, always. The wrapper records none and loses none:
--  a .tar.gz carries exactly what the tar carries, and a .iebcopy.gz carries
--  the unload's own entries. The three statistics functions answer for the
--  inner library.
--
--  WHAT A COMPRESSED STREAM THAT IS NOT AN ARCHIVE IS. PARSER.gz is one
--  member, compressed: a container of exactly one, named by the file name
--  without its suffix, as a plain file is (libraries.ads, "a plain file: a
--  container of exactly one member"). That is a library in the same thin
--  sense, and it reports None, since there is nowhere in the stream for a
--  statistic.
--
--  THE COST, STATED. There is no reading one member out of the middle:
--  the stream is decompressed from its start, so a listing of a compressed
--  archive costs the whole file. A caller is told through this rather than
--  finding out by waiting.
--
--  Written with LLM assistance from Claude (Opus 5) for the zOS-clones
--  project, 28 December 2026. An LLM is a tool, not an author.

with Libraries.Filed;

package Libraries.Compressed is

   type Handle (<>) is limited new Libraries.Filed.Base with private;

   --  Decompress and look: raises Malformed when the stream is not of the
   --  method its suffix claims, naming both.
   function Open (Path : String) return Handle;

   --  "gz", "bz2", "xz", "Z" -- the wrapper, with the inner kind beside it,
   --  as "gz of tar", because that is what a diagnostic has to say.
   overriding function Kind (A : Handle) return String;
   overriding function Cannot_Represent (A : Handle) return String;
   overriding procedure Load (A : in out Handle);

   --  Inherited from the library inside.
   overriding function Statistics_Held (A : Handle)
      return Statistics_Support;
   overriding function Statistics_Of_Format (A : Handle)
      return Statistics_Fidelity;
   overriding function Statistics_Mapping (A : Handle) return String;

   --  What was found inside: "tar", "iebcopy", "member" for a single
   --  compressed file, "unknown" where nothing matched.
   function Inner_Kind (A : Handle) return String;

   --  The library inside, for a caller that wants to ask it directly rather
   --  than through this wrapper. Null where Inner_Kind is "unknown".
   function Inner (A : Handle) return Library_Access;

private

   type Handle is limited new Libraries.Filed.Base with null record;

end Libraries.Compressed;
