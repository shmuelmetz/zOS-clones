--  Sources.Sequenced -- a stream whose records carry a sequence number in a
--  fixed column range: the third of Shmuel's four kinds of source
--  (sources.ads).
--
--  The number is part of the record image, as ISPF, IEBUPDTE and the
--  compilers see it: columns 73 to 80 of an 80-byte record, or 1 to 6 in
--  COBOL's old form. So two things follow, and this kind does both:
--
--    * the number is taken OUT of the text. A caller asking for a line gets
--      the statement, not the statement plus its number: numbering is the
--      source's business, and a line's text must not change meaning when the
--      numbers are renumbered or dropped.
--    * the number is a whole number, so it is kept as thousandths with no
--      fraction (sequence number 12 is 12_000), the same type a WYLBUR
--      stream's 12.345 uses.
--
--  Which columns hold the number is the caller's to say, because nothing in
--  the bytes can tell: 73 to 80 is the default, being what a FB 80 data set
--  with sequence numbers has. A record shorter than the field is numberless,
--  not an error, since the last record of a file is often short. A field
--  that is not digits, and not all blank, raises Malformed naming the line:
--  reading a wrong column range silently as data would be worse.
--
--  Written by Claude (Opus 5) for the zOS-clones project, 27 December 2026.

with Sources.Streamed;

with Members;

package Sources.Sequenced is

   type Handle (<>) is limited new Streamed.Base with private;

   --  The columns a sequence number is in, 1-based and inclusive.
   subtype Column is Positive range 1 .. 32_767;

   Default_First : constant Column := 73;
   Default_Last  : constant Column := 80;

   --  Open a file as a sequenced stream, saying which columns hold the
   --  number. Raises Sources.Streamed.Not_A_Stream when the path is not an
   --  ordinary file, Constraint_Error when Last is before First, and
   --  Sources.Malformed when a sequence field is neither digits nor blank.
   function Open
     (Path  : String;
      First : Column := Default_First;
      Last  : Column := Default_Last) return Handle;

   --  The same over a member's bytes: a member whose records carry a
   --  sequence field. From names the library, for the diagnostics.
   function Open_Member
     (Name  : String;
      Bytes : String;
      Attr  : Members.Member_Attributes;
      From  : String;
      First : Column := Default_First;
      Last  : Column := Default_Last) return Handle;

   overriding function Kind (S : Handle) return String;
   overriding function Cannot_Represent (S : Handle) return String;
   overriding function Numbered (S : Handle) return Boolean;
   overriding procedure Parse (S : in out Handle);

   --  The columns this stream's numbers are in, for a caller writing it
   --  back: the field must go back where it came from.
   function First_Column (S : Handle) return Column;
   function Last_Column (S : Handle) return Column;

private

   type Handle is limited new Streamed.Base with record
      From : Column := Default_First;
      To   : Column := Default_Last;
   end record;

end Sources.Sequenced;
