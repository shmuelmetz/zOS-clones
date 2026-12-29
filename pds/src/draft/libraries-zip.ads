--  Libraries.Zip -- a zip archive.
--
--  DRAFT, 28 December 2026. Specification only; see draft/README.md.
--
--  WHAT THIS IS. One file holding compressed entries and, at its end, a
--  central directory naming them. Unlike tar, a zip has a directory of its
--  own, so the member names and their offsets are read from one place at the
--  end rather than by walking the whole file; and unlike tar, a member's
--  octets are not simply there, so Content is overridden to decompress what
--  Raw_Content gives it.
--
--  STATISTICS: By_Extension. A zip entry has a comment of its own, defined to
--  be text, and that is where this project writes the keyword vocabulary of
--  pds/FORMATS.md 3 -- ZOSCLONES.version, ZOSCLONES.changed and the rest, one
--  keyword to a line. An archive written anywhere else has no such comment
--  and so carries no statistics, which is reported as unknown and never as
--  zero. The comment was proposed over an extra field because an extra field
--  needs an id assigned by the format's keeper and an unregistered id
--  collides without saying so; that choice is open (FORMATS.md 7).
--
--  WHAT IT CANNOT REPRESENT. The record format and the record length, unless
--  the keywords carry them; the code page likewise. A zip records a file's
--  modification time, which is not the ISPF changed date, and the two are not
--  confused here: the keyword is read for the statistic, the zip time for
--  nothing.
--
--  THE DECOMPRESSOR IS NOT WRITTEN HERE. Deflate is the method in every zip
--  that matters and it is not this project's business to implement it: the
--  body is to use the platform's own library (zlib where there is one), named
--  in BUILD.md as a requirement of this class alone, so that a build without
--  it still has every other format.
--
--  Written with LLM assistance from Claude (Opus 5) for the zOS-clones
--  project, 28 December 2026. An LLM is a tool, not an author.

with Libraries.Filed;

--  WRITING (Shmuel, 28 December 2026: "zip supports adding/replacing members,
--  at the expense of space"). A zip can take a new member -- append its local
--  header and data, rewrite the central directory -- and can replace one the
--  same way, the directory pointing at the new copy while the old copy's
--  octets stay in the file as dead space. So this class is to override the
--  write operations of libraries.ads when they are written, and to report
--  that dead space as waste in Space_Of, since it is the same thing a PDS
--  calls waste and the same compress recovers it (pds/FORMATS.md 5.3).

package Libraries.Zip is

   type Handle (<>) is limited new Libraries.Filed.Base with private;

   --  Raises Malformed when the central directory is absent or contradicts
   --  the local headers, naming the entry.
   function Open (Path : String) return Handle;

   overriding function Kind (A : Handle) return String;   --  "zip"
   overriding function Cannot_Represent (A : Handle) return String;
   overriding procedure Load (A : in out Handle);

   --  The octets, decompressed. The only format so far that needs this.
   overriding function Content (A : Handle; Name : String) return String;

   --  By_Extension: the entry comment, in the vocabulary of FORMATS.md 3.
   overriding function Statistics_Held (A : Handle)
      return Statistics_Support;
   overriding function Statistics_Of_Format (A : Handle)
      return Statistics_Fidelity;
   overriding function Statistics_Mapping (A : Handle) return String;

   --  Whether this archive actually carries the keywords, which is not the
   --  same question as whether the format could: a caller copying out of it
   --  wants to know what is there, not what might have been.
   function Has_Our_Keywords (A : Handle) return Boolean;

   --  The compression method an entry uses, named, so that a member this
   --  build cannot decompress is refused with the method in the message
   --  rather than with a wrong answer.
   function Method (A : Handle; Name : String) return String;

private

   type Handle is limited new Libraries.Filed.Base with null record;

end Libraries.Zip;
