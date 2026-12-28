--  Streams -- a stream: a sequential byte stream, read as one datum.
--
--  Shmuel's taxonomy, 27 December 2026:
--
--    source
--        member of concatenation
--        stream
--    concatenation
--    library
--        iebcopy / pds / gz / tar / zip
--
--  A stream is one of the two kinds of SOURCE, beside a member of a
--  concatenation. It is not a library and has no members: it is the
--  sequential data set, the file on its own. So this package implements
--  Libraries.Library not at all -- a stream never goes into a concatenation,
--  because a concatenation holds libraries.
--
--  What a stream knows about itself is what its extended attribute says,
--  where the file system carries one -- the code page it kept when it was
--  carried in on its own -- and its length in bytes. No statistics, because
--  nothing holds them: those fields read unknown, not zero.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Members;

package Streams is

   type Stream (<>) is tagged limited private;

   --  A stream is reached by access where a source holds it and it must
   --  outlive that source (sources.ads).
   type Stream_Access is access all Stream;

   --  Open a file as a stream. Its code page comes from the file's extended
   --  attribute where the file system carries one.
   function Open (Path : String) return Stream;

   --  Raised when the path is not an ordinary file. Text: the path, and what
   --  it is instead.
   Not_A_Stream : exception;

   --  "stream", for a diagnostic that must say what was read.
   function Kind (S : Stream) return String;

   --  What a stream cannot hold, for a caller about to write to one.
   function Cannot_Represent (S : Stream) return String;

   --  Its path, and the simple name it is known by.
   function Path (S : Stream) return String;
   function Name (S : Stream) return String;

   function Attributes (S : Stream) return Members.Member_Attributes;
   function Content (S : Stream) return String;

private

   type Stream (Path_Length, Name_Length : Natural) is tagged limited record
      File_Path : String (1 .. Path_Length);
      Base_Name : String (1 .. Name_Length);
      Attr      : Members.Member_Attributes;
   end record;

end Streams;
