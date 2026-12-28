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
--  STATISTICS: Inherited where the stream holds an archive. A .tar.gz carries
--  exactly what the tar carries and a compressed unload carries the unload's
--  own entries, so the three statistics functions answer for the inner
--  library and this wrapper adds and loses nothing.
--
--  WHAT A COMPRESSED STREAM THAT IS NOT AN ARCHIVE IS. PARSER.gz is one
--  member, compressed: a container of exactly one (libraries.ads, "a plain
--  file: a container of exactly one member"). For gz that member is
--  By_Extension and not None, which the first draft of this specification had
--  wrong: a gzip header has optional fields of its own -- the original file
--  name, a comment, and extra subfields each under a two-octet id, which is a
--  place made for data belonging to whoever wrote the stream. So the member
--  takes its name from the original-name field where there is one, rather
--  than from the file name with its suffix struck off, and the statistics go
--  in an extra subfield in the vocabulary of pds/FORMATS.md 3. Not in the
--  comment, which is Latin-1 text and could not hold a userid in Hebrew or a
--  code page name outside Latin-1 without mangling it. The stream's
--  modification time is the file's and not the ISPF changed date, and the two
--  are not conflated.
--
--  bz2, xz and Z have no such header field, so for them a single member is
--  None and an archive is Inherited, with nothing in between.
--
--  The gz header fields are to be verified against RFC 1952 before any of
--  this is written (pds/FORMATS.md 5.1).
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

   --  The name the gz header carries for what was compressed, empty where the
   --  header has none or the method is not gz. A single member is named by
   --  this in preference to the file name.
   function Original_Name (A : Handle) return String;

   --  The library inside, for a caller that wants to ask it directly rather
   --  than through this wrapper. Null where Inner_Kind is "unknown".
   function Inner (A : Handle) return Library_Access;

private

   type Handle is limited new Libraries.Filed.Base with null record;

end Libraries.Compressed;
