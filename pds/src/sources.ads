--  Sources -- what a program reads: a member of a concatenation, or a stream.
--
--  Shmuel's taxonomy, 27 December 2026, and his words with it: "how does
--  sources make sense? a library has multiple members with non picked out. a
--  source would be a specific member", "either a member of a concatenation or
--  a stream", "don't conflate container with concatenation".
--
--    source
--        member of concatenation
--        stream
--    concatenation
--    library
--        iebcopy / pds / gz / tar / zip
--
--  So a source is one of exactly two things, and this package offers exactly
--  those two ways in:
--
--    Open (Chain, "MEMBER")   a member of a concatenation. The chain says
--                             which part answers; the source is then held by
--                             that library, so reading and writing go where
--                             the member actually lives.
--    Open (Stream)            a stream: the sequential data set, which has no
--                             member to pick.
--
--  A library (libraries.ads) is searched and has nothing picked out; a
--  concatenation (concatenations.ads) is an ordered list of libraries and is
--  not a library itself. Reading one library means a concatenation of one
--  part, which is what a DD naming one data set is -- the two remain distinct
--  types, so nothing is conflated.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Members;
with Libraries;
with Concatenations;
with Streams;

package Sources is

   type Source (<>) is tagged limited private;

   --  Which of the two a source is.
   type Source_Sort is (Member_Of_Concatenation, A_Stream);
   function Sort_Of (S : Source) return Source_Sort;

   --  A member of a concatenation. Raises Libraries.Not_Found, naming the
   --  member, when no part of the chain holds it. The chain must outlive the
   --  source: a concatenation is built once and read many times.
   function Open
     (From : not null Concatenations.Chain_Access; Member : String)
      return Source;

   --  A stream. The stream must outlive the source, for the same reason.
   function Open (From : not null Streams.Stream_Access) return Source;

   --  What was picked, as its holder spells it, not as the caller typed it: a
   --  caseless match must not hide which case is recorded. For a stream, the
   --  file's simple name.
   function Name (S : Source) return String;

   --  What holds it -- a library's own kind ("pds", "tar", "zip", "iebcopy",
   --  "gz") or "stream" -- and, for a member, which part of the concatenation
   --  it was found in; 0 for a stream, which is in none.
   function Held_In (S : Source) return String;
   function Part_Number (S : Source) return Natural;

   --  The library it was found in, for the callers that need what only one
   --  kind offers, such as a PDS member's path. Null for a stream.
   function Held_By (S : Source) return Libraries.Library_Access;

   --  What its holder cannot represent, so that a caller about to write
   --  through this source can say what will be lost rather than guess.
   function Cannot_Represent (S : Source) return String;

   --  What its holder knows about it: statistics, record format and length,
   --  code page and where that came from. Read when the source was opened,
   --  so a caller need not ask again.
   function Attributes (S : Source) return Members.Member_Attributes;

   --  The bytes, as its holder has them. No code page conversion here: that
   --  is the record I/O service's work, and it is given the source so that it
   --  knows which page to convert from.
   function Content (S : Source) return String;

   --  The code page it is in, "" where none is known, and the question a
   --  caller asks before applying the installation default and saying that it
   --  did (framework.md 4.1).
   function Code_Page (S : Source) return String;
   function Code_Page_Unknown (S : Source) return Boolean;

private

   type Source (Sort : Source_Sort; Name_Length : Natural) is
     tagged limited record
      Member : String (1 .. Name_Length);
      Attr   : Members.Member_Attributes;
      case Sort is
         when Member_Of_Concatenation =>
            --  The library the chain resolved to, not the chain: that is
            --  where the member lives.
            Held : Libraries.Library_Access;
            Part : Positive := 1;
         when A_Stream =>
            Held_Stream : Streams.Stream_Access;
      end case;
   end record;

end Sources;
